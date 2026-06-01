include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "../../terraform/modules/retraced-demo"
  extra_arguments "kube_no_proxy" {
    commands = ["init", "validate", "plan", "apply", "destroy", "refresh", "import", "output"]
    env_vars = {
      NO_PROXY   = local.no_proxy
      no_proxy   = local.no_proxy
      HTTP_PROXY = ""
      HTTPS_PROXY = ""
      ALL_PROXY  = ""
      http_proxy = ""
      https_proxy = ""
      all_proxy  = ""
    }
  }
}

locals {
  kubeconfig_path = get_env("KUBECONFIG", pathexpand("~/.kube/config"))
  kube_context    = get_env("KUBE_CONTEXT", "microk8s")
  no_proxy        = "127.0.0.1,localhost,.svc,.cluster.local"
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
  environment_name            = "local-test"
  namespace                   = "retraced-demo-local-test"
  storage_class_name          = "microk8s-hostpath"
  ingress_host                = "retraced-demo.local-test.internal"
  ingress_class_name          = "public"
  retraced_api_base           = "http://retraced-demo.local-test.internal/auditlog"
  retraced_api_replicas       = 2
  retraced_processor_replicas = 2
  demo_ui_replicas            = 2
  demo_project_id             = "local-test"
  demo_project_name           = "local-test"
  demo_publisher_api_key      = "local-test"
}
