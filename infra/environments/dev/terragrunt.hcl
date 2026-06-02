include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "../../terraform/modules/retraced-demo"
  extra_arguments "kube_no_proxy" {
    commands = ["init", "validate", "plan", "apply", "destroy", "refresh", "import", "output"]
    env_vars = {
      NO_PROXY    = local.no_proxy
      no_proxy    = local.no_proxy
      HTTP_PROXY  = ""
      HTTPS_PROXY = ""
      ALL_PROXY   = ""
      http_proxy  = ""
      https_proxy = ""
      all_proxy   = ""
    }
  }
}

locals {
  kubeconfig_path = get_env("KUBECONFIG", pathexpand("~/.kube/config"))
  kube_context    = get_env("KUBE_CONTEXT", "k3d-retraced-demo")
  no_proxy        = "127.0.0.1,localhost,host.docker.internal,.k3d.internal,.svc,.cluster.local"
}

generate "provider" {
  path      = "provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<-EOF
    provider "kubernetes" {
      config_path    = "${replace(local.kubeconfig_path, "\\", "\\\\")}"
      config_context = "${local.kube_context}"
    }
  EOF
}

inputs = {
  environment_name            = "dev"
  namespace                   = "retraced-demo-dev"
  storage_class_name          = "local-path"
  ingress_host                = "retraced-demo.localhost"
  ingress_class_name          = "traefik"
  retraced_api_base           = "http://retraced-demo.localhost/auditlog"
  retraced_api_replicas       = 1
  retraced_processor_replicas = 1
  demo_ui_replicas            = 1
  demo_project_id             = "dev"
  demo_project_name           = "dev"
  demo_publisher_api_key      = "dev"
}
