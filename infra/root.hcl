remote_state {
  backend = "local"

  generate = {
    path      = "backend.tf"
    if_exists = "overwrite_terragrunt"
  }

  config = {
    path = "${get_terragrunt_dir()}/terraform.tfstate"
  }
}

locals {
  repo_root = dirname(find_in_parent_folders("docker-compose.yaml"))
}

inputs = {
  retraced_image_tag   = "1.13.1"
  admin_root_token     = "dev"
  hmac_secret_admin    = "demo-admin-secret"
  hmac_secret_viewer   = "demo-viewer-secret"
  postgres_user        = "retraced"
  postgres_password    = "password"
  postgres_database    = "retraced"
  demo_group_id        = "acme-co"
  demo_group_name      = "Acme Co"
  demo_viewer_actor_id = "auditor@acme-co.demo"
  demo_view_log_action = "demo.auditlog.view"
  demo_ui_files = {
    "server.js"                  = file("${local.repo_root}/demo-ui/server.js")
    "lib.retraced-demo.mjs"      = file("${local.repo_root}/demo-ui/lib/retraced-demo.mjs")
    "scripts.seed-demo-data.mjs" = file("${local.repo_root}/demo-ui/scripts/seed-demo-data.mjs")
    "public.index.html"          = file("${local.repo_root}/demo-ui/public/index.html")
    "public.app.js"              = file("${local.repo_root}/demo-ui/public/app.js")
    "public.styles.css"          = file("${local.repo_root}/demo-ui/public/styles.css")
  }
}
