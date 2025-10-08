# facade-template-tf-module-continer-instances_pnp

This module is used to create an Azure Container Instance (ACI, but also referred to as a Container Group).

Since no ACI is allowed to serve content without authentication, this module will not only create an ACI with the specified container(s), it will also setup a oauth2 proxy and redis server.
Most settings should work for generic deployments, but if not there are values that can be adjusted using variables.
