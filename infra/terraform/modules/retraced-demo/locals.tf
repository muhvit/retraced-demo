locals {
  app_name       = "retraced-demo"
  retraced_image = "retracedhq/retraced:${var.retraced_image_tag}"

  names = {
    postgres             = "postgres"
    opensearch           = "opensearch"
    nsqd                 = "nsqd"
    retraced_api         = "retraced-api"
    retraced_processor   = "retraced-processor"
    retraced_cron        = "retraced-cron"
    retraced_bootstrap   = "retraced-bootstrap"
    postgres_migration   = "postgres-migration"
    opensearch_migration = "opensearch-migration"
    demo_seed            = "demo-seed"
    demo_ui              = "demo-ui"
    demo_ui_files        = "demo-ui-files"
    retraced_config      = "retraced-config"
    demo_config          = "demo-config"
    retraced_secret      = "retraced-secret"
    ingress              = "demo-ui"
  }

  base_labels = {
    "app.kubernetes.io/part-of"     = local.app_name
    "app.kubernetes.io/environment" = var.environment_name
    "app.kubernetes.io/managed-by"  = "terraform"
  }

  retraced_api_base = var.retraced_api_base != "" ? var.retraced_api_base : "http://${local.names.retraced_api}:3000/auditlog"

  retraced_common_env = {
    POSTGRES_HOST       = local.names.postgres
    POSTGRES_USER       = var.postgres_user
    POSTGRES_PASSWORD   = var.postgres_password
    POSTGRES_DATABASE   = var.postgres_database
    POSTGRES_PORT       = "5434"
    POSTGRES_POOL_SIZE  = "10"
    ELASTICSEARCH_NODES = "http://${local.names.opensearch}:9200"
    NSQD_HOST           = local.names.nsqd
    NSQD_TCP_PORT       = "4150"
    NSQD_HTTP_PORT      = "4151"
    API_BASE_URL_PATH   = "/auditlog"
    RETRACED_API_BASE   = local.retraced_api_base
    LOG_LEVEL           = var.log_level
    PG_SEARCH           = var.pg_search
  }

  demo_common_env = {
    PORT                          = "4000"
    RETRACED_INTERNAL_ENDPOINT    = "http://${local.names.retraced_api}:3000/auditlog"
    RETRACED_PUBLIC_BASE_PATH     = "/auditlog"
    RETRACED_PUBLISHER_PROJECT_ID = var.demo_project_id
    RETRACED_PUBLISHER_API_KEY    = var.demo_publisher_api_key
    DEMO_GROUP_ID                 = var.demo_group_id
    DEMO_GROUP_NAME               = var.demo_group_name
    DEMO_VIEWER_ACTOR_ID          = var.demo_viewer_actor_id
    DEMO_VIEW_LOG_ACTION          = var.demo_view_log_action
  }

  wait_for_postgres = <<-EOT
    until nc -z ${local.names.postgres} 5434; do
      echo waiting for postgres;
      sleep 2;
    done
  EOT

  wait_for_opensearch = <<-EOT
    until nc -z ${local.names.opensearch} 9200; do
      echo waiting for opensearch;
      sleep 2;
    done
  EOT

  wait_for_nsqd = <<-EOT
    until nc -z ${local.names.nsqd} 4150; do
      echo waiting for nsqd;
      sleep 2;
    done
  EOT

  wait_for_retraced_api = <<-EOT
    until nc -z ${local.names.retraced_api} 3000; do
      echo waiting for retraced-api;
      sleep 2;
    done
  EOT
}
