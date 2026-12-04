# Building Images for Oracle Cloud Infrastructure (OCI)

## Prerequisites

- An OCI account
- [The OCI plugin for Packer supports three options for authentication](https://www.packer.io/docs/builders/oracle/oci#authentication)
  . You may use any of these options when building the Cluster API images.

## Building Images

The build [prerequisites](../capi.md#prerequisites) for using `image-builder` for
building OCI images are managed by running the following command from images/capi directory.

```bash
make deps-oci
```

From the `images/capi` directory, run `make build-oci-<OS>` where `<OS>` is
the desired operating system. The available choices are listed via `make help`.

### Configuration

In addition to the configuration found in `images/capi/packer/config`, the `oci`
directory includes several JSON files that define the default configuration for
the different operating systems.

| File | Description |
|------|-------------|
| `oracle-linux-9.json` | The settings for the Oracle Linux 9 image |
| `ubuntu-2204.json` | The settings for the Ubuntu 22.04 image |
| `windows-2019.json` | The settings for the Windows Server 2019 image |
| `windows-2022.json` | The settings for the Windows Server 2022 image |

#### Common options

This table lists several common options that a user must set via
`PACKER_VAR_FILES` to customize their build behavior.  This is not an exhaustive
list, and greater explanation can be found in the
[Packer documentation for the OCI builder](https://www.packer.io/docs/builders/oracle/oci#required-configuration-parameters).

| Variable | Description | Default | Mandatory |
|----------|-------------|---------|---------|
| `base_image_ocid` | The OCID of an existing image to build upon. | | No |
| `compartment_ocid` | The OCID of the compartment that the instance will run in. |  | Yes |
| `subnet_ocid` |  The OCID of the subnet within which a new instance is launched and provisioned. |  | Yes |
| `availability_domain` | The name of the Availability Domain within which a new instance is launched and provisioned. The names of the Availability Domains have a prefix that is specific to your tenancy. |  | Yes |
| `shape` | The compute shape of the build instance. | `VM.Standard.E4.Flex` | No |
| `instance_options_are_legacy_imds_endpoints_disabled` | Whether to disable legacy IMDS endpoints on launched build instances. | `true` | No |

#### Steps to create Packer VAR file

Create a file with the following contents and name it as `oci.json`

```json
{
  "compartment_ocid": "Fill compartment OCID here",
  "subnet_ocid": "Fill Subnet OCID here",
  "availability_domain": "Fill Availability Domain here"
}
```

#### Example make command with Packer VAR file

```bash
PACKER_VAR_FILES=oci.json make build-oci-oracle-linux-9
```

#### Build an Arm based image

Building an Arm based image requires some overrides to use the correct installation files . An example for an
`oci.json` file  for Arm is shown below. The parameters for containerd, crictl and Kubernetes
has to point to the corresponding URL for Arm. The containerd SHA can be changed appropriately, the containerd version
is defined in images/capi/packer/config/containerd.json.

```json
{
  "compartment_ocid": "Fill compartment OCID here",
  "subnet_ocid": "Fill Subnet OCID here",
  "availability_domain": "Fill Availability Domain here",
  "shape": "VM.Standard.A1.Flex",
  "kubernetes_rpm_repo": "https://packages.cloud.google.com/yum/repos/kubernetes-el7-aarch64",
}
```

### Building a Windows image

Set the region in the OCI configuration that Packer uses. Allow the Packer host to reach the build instance on TCP port 5986 for Windows Remote Management (WinRM).

Export `OPC_USER_PASSWORD` for the `opc` account on the build instance. Packer uses this password to connect. Use at least 12 characters and follow [Microsoft's password policy](https://learn.microsoft.com/previous-versions/windows/it-pro/windows-server-2012-R2-and-2012/hh994562(v=ws.11)).

Image Builder writes the password in plain text to `images/capi/packer/oci/scripts/winrm_bootstrap.txt`. If the build fails or stops early, remove this file.

#### Build a Windows Server 2022 image for an OCI VM

The default shape is `VM.Standard.E4.Flex`. The recipe disables the Windows hypervisor. Use process isolation for Windows containers.

From `images/capi`, run the following command with your [Packer variable file](#steps-to-create-packer-var-file).

```bash
PACKER_VAR_FILES=oci.json make build-oci-windows-2022
```

#### Build a Windows Server 2019 image for bare metal

Select a Windows Server 2019 Datacenter platform image that supports your bare metal shape. Use the same shape to build the image and launch the instance.

This `oci.json` example uses the [Windows Server 2019 Datacenter platform image for BM.Standard.E4.128 in us-ashburn-1](https://docs.oracle.com/iaas/images/image/ffa1ec8d-694e-4df7-b5ec-3e8061a7ecdf/). Replace the placeholders with your OCI values.

```json
{
  "build_name": "windows",
  "base_image_ocid": "<image_OCID>",
  "ocpus": "128",
  "shape": "BM.Standard.E4.128",
  "compartment_ocid": "Fill compartment OCID here",
  "subnet_ocid": "Fill Subnet OCID here",
  "availability_domain": "Fill Availability Domain here"
}
```

From `images/capi`, run the build.

```bash
PACKER_VAR_FILES=oci.json make build-oci-windows-2019
```
