# Phase 2, the rehearsal on OVH Public Cloud (hourly, paid by the $200
# credit until 2027-01-11): the hosts topology.nix marks `rehearsal`, and an
# object-locked bucket for the backup drill.  Everything here is destroyed
# after a run (`nix run .#tf -- rehearsal destroy`).
#
# OpenTofu does not install the OS (nixos-anywhere, `nix run .#install`),
# configure it (hosts/rehearsal.nix) or hold secrets.  An apply never
# reinstalls a box: boot_from and the key are ignored after creation.
{ lib, topology, keys, ... }:
let
  project = "\${var.ovh_project}";
  hosts = lib.filterAttrs (_: h: h.kind == "cloud" && h.tofu && (h.rehearsal or false)) topology.hosts;
  regions = lib.unique (lib.mapAttrsToList (_: h: h.region) hosts);
  rid = r: lib.toLower r;
  ipv4 = name: "\${one([for a in ovh_cloud_project_instance.${name}.addresses : a.ip if a.version == 4])}";
  bucket = "hhefesto-hosting-rehearsal-backup";
in
{
  terraform.required_providers.ovh.source = "ovh/ovh";

  variable.ovh_project = {
    type = "string";
    description = "The OVH Public Cloud project id (its service_name).";
  };

  provider.ovh.endpoint = topology.ovh.endpoint;

  data.ovh_cloud_project_images = lib.listToAttrs (map (r: {
    name = rid r;
    value = { service_name = project; region = r; os_type = "linux"; };
  }) regions);

  data.ovh_cloud_project_flavors = lib.listToAttrs (map (r: {
    name = rid r;
    value = { service_name = project; region = r; };
  }) regions);

  resource.ovh_cloud_project_instance = lib.mapAttrs (name: h: {
    service_name = project;
    region = h.region;
    name = "hosting-${name}";
    billing_period = "hourly";
    flavor = [{
      flavor_id = "\${one([for f in data.ovh_cloud_project_flavors.${rid h.region}.flavors : f.id if f.name == \"${h.flavor}\" && f.os_type == \"linux\"])}";
    }];
    boot_from = [{
      image_id = "\${one([for i in data.ovh_cloud_project_images.${rid h.region}.images : i.id if i.name == \"${h.image}\"])}";
    }];
    network = [{ public = true; }];
    ssh_key_create = [{
      name = "hosting-${name}-admin";
      public_key = keys.admin;
    }];
    lifecycle.ignore_changes = [ "boot_from" "ssh_key_create" ];
  }) hosts;

  # the third backup copy's bucket: versioned and object-locked (governance,
  # one day: the rehearsal is destroyed after its drill)
  resource.ovh_cloud_project_storage.backup = {
    service_name = project;
    region_name = topology.ovh.backupRegion;
    name = bucket;
    versioning.status = "enabled";
    object_lock = {
      status = "enabled";
      rule = { mode = "governance"; period = "P1D"; };
    };
  };

  # The bucket's writer (a project user, its S3 key and its policy) waits:
  # a new project may not make users yet (POST /cloud/project/{id}/user:
  # 403 "You are not allowed", 12-12; OVH lifts it after the first
  # invoices).  Until then the bucket's lock is checked through the API.
  resource.ovh_cloud_project_user.backup = lib.mkIf topology.ovh.s3Users {
    service_name = project;
    description = "hosting rehearsal backup writer (tf/rehearsal.nix)";
    role_name = "objectstore_operator";
  };

  resource.ovh_cloud_project_user_s3_credential.backup = lib.mkIf topology.ovh.s3Users {
    service_name = project;
    user_id = "\${ovh_cloud_project_user.backup.id}";
  };

  # the writer may list, read, add and delete (a delete on a versioned
  # bucket only adds a marker); erasing a version or bypassing the lock is
  # not granted, which the drill checks
  resource.ovh_cloud_project_user_s3_policy.backup = lib.mkIf topology.ovh.s3Users {
    service_name = project;
    user_id = "\${ovh_cloud_project_user.backup.id}";
    policy = builtins.toJSON {
      Statement = [{
        Sid = "Backup";
        Effect = "Allow";
        Action = [
          "s3:GetObject" "s3:PutObject" "s3:DeleteObject" "s3:ListBucket"
          "s3:ListBucketVersions" "s3:GetObjectVersion" "s3:GetBucketLocation"
          "s3:GetObjectRetention" "s3:GetBucketObjectLockConfiguration"
          "s3:ListMultipartUploadParts" "s3:AbortMultipartUpload"
        ];
        Resource = [ "arn:aws:s3:::${bucket}" "arn:aws:s3:::${bucket}/*" ];
      }];
    };
  };

  output = lib.mapAttrs (name: _: { value = ipv4 name; }) hosts // lib.optionalAttrs topology.ovh.s3Users {
    backup_s3 = {
      sensitive = true;
      value = {
        endpoint = "https://s3.${lib.toLower topology.ovh.backupRegion}.io.cloud.ovh.net";
        bucket = bucket;
        access_key_id = "\${ovh_cloud_project_user_s3_credential.backup.access_key_id}";
        secret_access_key = "\${ovh_cloud_project_user_s3_credential.backup.secret_access_key}";
      };
    };
  };
}
