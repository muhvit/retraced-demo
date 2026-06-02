resource "kubernetes_namespace_v1" "this" {
  metadata {
    name   = var.namespace
    labels = local.base_labels
  }
}

resource "kubernetes_config_map_v1" "retraced_config" {
  metadata {
    name      = local.names.retraced_config
    namespace = kubernetes_namespace_v1.this.metadata[0].name
    labels    = local.base_labels
  }

  data = local.retraced_common_env
}

resource "kubernetes_secret_v1" "retraced_secret" {
  metadata {
    name      = local.names.retraced_secret
    namespace = kubernetes_namespace_v1.this.metadata[0].name
    labels    = local.base_labels
  }

  data = {
    ADMIN_ROOT_TOKEN       = var.admin_root_token
    HMAC_SECRET_ADMIN      = var.hmac_secret_admin
    HMAC_SECRET_VIEWER     = var.hmac_secret_viewer
    POSTGRES_PASSWORD      = var.postgres_password
    DEMO_PUBLISHER_API_KEY = var.demo_publisher_api_key
  }

  type = "Opaque"
}

resource "kubernetes_config_map_v1" "demo_config" {
  metadata {
    name      = local.names.demo_config
    namespace = kubernetes_namespace_v1.this.metadata[0].name
    labels    = local.base_labels
  }

  data = local.demo_common_env
}

resource "kubernetes_config_map_v1" "demo_ui_files" {
  metadata {
    name      = local.names.demo_ui_files
    namespace = kubernetes_namespace_v1.this.metadata[0].name
    labels    = local.base_labels
  }

  data = var.demo_ui_files
}

resource "kubernetes_service_v1" "postgres" {
  metadata {
    name      = local.names.postgres
    namespace = kubernetes_namespace_v1.this.metadata[0].name
    labels    = merge(local.base_labels, { app = local.names.postgres })
  }

  spec {
    cluster_ip = "None"

    selector = {
      app = local.names.postgres
    }

    port {
      name        = "postgres"
      port        = 5434
      target_port = 5434
    }
  }
}

resource "kubernetes_service_v1" "opensearch" {
  metadata {
    name      = local.names.opensearch
    namespace = kubernetes_namespace_v1.this.metadata[0].name
    labels    = merge(local.base_labels, { app = local.names.opensearch })
  }

  spec {
    cluster_ip = "None"

    selector = {
      app = local.names.opensearch
    }

    port {
      name        = "http"
      port        = 9200
      target_port = 9200
    }
  }
}

resource "kubernetes_service_v1" "nsqd" {
  metadata {
    name      = local.names.nsqd
    namespace = kubernetes_namespace_v1.this.metadata[0].name
    labels    = merge(local.base_labels, { app = local.names.nsqd })
  }

  spec {
    cluster_ip = "None"

    selector = {
      app = local.names.nsqd
    }

    port {
      name        = "tcp"
      port        = 4150
      target_port = 4150
    }

    port {
      name        = "http"
      port        = 4151
      target_port = 4151
    }
  }
}

resource "kubernetes_service_v1" "retraced_api" {
  metadata {
    name      = local.names.retraced_api
    namespace = kubernetes_namespace_v1.this.metadata[0].name
    labels    = merge(local.base_labels, { app = local.names.retraced_api })
  }

  spec {
    selector = {
      app = local.names.retraced_api
    }

    port {
      name        = "http"
      port        = 3000
      target_port = 3000
    }
  }
}

resource "kubernetes_service_v1" "demo_ui" {
  metadata {
    name      = local.names.demo_ui
    namespace = kubernetes_namespace_v1.this.metadata[0].name
    labels    = merge(local.base_labels, { app = local.names.demo_ui })
  }

  spec {
    selector = {
      app = local.names.demo_ui
    }

    port {
      name        = "http"
      port        = 4000
      target_port = 4000
    }
  }
}

resource "kubernetes_stateful_set_v1" "postgres" {
  metadata {
    name      = local.names.postgres
    namespace = kubernetes_namespace_v1.this.metadata[0].name
    labels    = merge(local.base_labels, { app = local.names.postgres })
  }

  spec {
    service_name = kubernetes_service_v1.postgres.metadata[0].name
    replicas     = 1

    selector {
      match_labels = {
        app = local.names.postgres
      }
    }

    template {
      metadata {
        labels = merge(local.base_labels, { app = local.names.postgres })
      }

      spec {
        container {
          name              = "postgres"
          image             = "postgres:16.4"
          image_pull_policy = var.image_pull_policy
          args              = ["-p", "5434"]

          env {
            name  = "PGDATA"
            value = "/var/lib/postgresql/data/pgdata"
          }

          env {
            name  = "POSTGRES_USER"
            value = var.postgres_user
          }

          env {
            name  = "POSTGRES_PASSWORD"
            value = var.postgres_password
          }

          env {
            name  = "POSTGRES_DB"
            value = var.postgres_database
          }

          port {
            container_port = 5434
            name           = "postgres"
          }

          volume_mount {
            name       = "data"
            mount_path = "/var/lib/postgresql/data"
          }

          readiness_probe {
            tcp_socket {
              port = 5434
            }

            initial_delay_seconds = 5
            period_seconds        = 10
          }
        }
      }
    }

    volume_claim_template {
      metadata {
        name = "data"
      }

      spec {
        access_modes       = ["ReadWriteOnce"]
        storage_class_name = var.storage_class_name

        resources {
          requests = {
            storage = var.postgres_storage_size
          }
        }
      }
    }
  }
}

resource "kubernetes_stateful_set_v1" "opensearch" {
  metadata {
    name      = local.names.opensearch
    namespace = kubernetes_namespace_v1.this.metadata[0].name
    labels    = merge(local.base_labels, { app = local.names.opensearch })
  }

  spec {
    service_name = kubernetes_service_v1.opensearch.metadata[0].name
    replicas     = 1

    selector {
      match_labels = {
        app = local.names.opensearch
      }
    }

    template {
      metadata {
        labels = merge(local.base_labels, { app = local.names.opensearch })
      }

      spec {
        security_context {
          fs_group = 1000
        }

        container {
          name              = "opensearch"
          image             = "opensearchproject/opensearch:2.19.1"
          image_pull_policy = var.image_pull_policy

          env {
            name  = "discovery.type"
            value = "single-node"
          }

          env {
            name  = "OPENSEARCH_JAVA_OPTS"
            value = "-Xms512m -Xmx512m"
          }

          env {
            name  = "DISABLE_INSTALL_DEMO_CONFIG"
            value = "true"
          }

          env {
            name  = "DISABLE_SECURITY_PLUGIN"
            value = "true"
          }

          port {
            container_port = 9200
            name           = "http"
          }

          volume_mount {
            name       = "data"
            mount_path = "/usr/share/opensearch/data"
          }

          readiness_probe {
            tcp_socket {
              port = 9200
            }

            initial_delay_seconds = 15
            period_seconds        = 10
          }
        }
      }
    }

    volume_claim_template {
      metadata {
        name = "data"
      }

      spec {
        access_modes       = ["ReadWriteOnce"]
        storage_class_name = var.storage_class_name

        resources {
          requests = {
            storage = var.opensearch_storage_size
          }
        }
      }
    }
  }
}

resource "kubernetes_stateful_set_v1" "nsqd" {
  metadata {
    name      = local.names.nsqd
    namespace = kubernetes_namespace_v1.this.metadata[0].name
    labels    = merge(local.base_labels, { app = local.names.nsqd })
  }

  spec {
    service_name = kubernetes_service_v1.nsqd.metadata[0].name
    replicas     = 1

    selector {
      match_labels = {
        app = local.names.nsqd
      }
    }

    template {
      metadata {
        labels = merge(local.base_labels, { app = local.names.nsqd })
      }

      spec {
        container {
          name              = "nsqd"
          image             = "nsqio/nsq:v1.2.1"
          image_pull_policy = var.image_pull_policy
          command           = ["nsqd", "-log-level", var.log_level, "-data-path", "/data"]

          port {
            container_port = 4150
            name           = "tcp"
          }

          port {
            container_port = 4151
            name           = "http"
          }

          volume_mount {
            name       = "data"
            mount_path = "/data"
          }

          readiness_probe {
            tcp_socket {
              port = 4150
            }

            initial_delay_seconds = 5
            period_seconds        = 10
          }
        }
      }
    }

    volume_claim_template {
      metadata {
        name = "data"
      }

      spec {
        access_modes       = ["ReadWriteOnce"]
        storage_class_name = var.storage_class_name

        resources {
          requests = {
            storage = var.nsqd_storage_size
          }
        }
      }
    }
  }
}

resource "kubernetes_manifest" "postgres_migration" {
  depends_on = [
    kubernetes_stateful_set_v1.postgres,
  ]

  computed_fields = [
    "spec.selector",
    "spec.template.metadata.labels",
  ]

  manifest = {
    apiVersion = "batch/v1"
    kind       = "Job"
    metadata = {
      name      = local.names.postgres_migration
      namespace = kubernetes_namespace_v1.this.metadata[0].name
      labels    = merge(local.base_labels, { app = local.names.postgres_migration })
    }
    spec = {
      backoffLimit            = 3
      ttlSecondsAfterFinished = 300
      template = {
        metadata = {
          labels = merge(local.base_labels, { app = local.names.postgres_migration })
        }
        spec = {
          restartPolicy = "OnFailure"
          initContainers = [
            {
              name            = "wait-for-postgres"
              image           = var.busybox_image
              imagePullPolicy = var.image_pull_policy
              command         = ["sh", "-c", local.wait_for_postgres]
            }
          ]
          containers = [
            {
              name            = "postgres-migration"
              image           = local.retraced_image
              imagePullPolicy = var.image_pull_policy
              command         = ["node", "--enable-source-maps", "build/src/_db/runner-lite.js", "pg"]
              envFrom = [
                {
                  configMapRef = {
                    name = kubernetes_config_map_v1.retraced_config.metadata[0].name
                  }
                },
                {
                  secretRef = {
                    name = kubernetes_secret_v1.retraced_secret.metadata[0].name
                  }
                },
              ]
            }
          ]
        }
      }
    }
  }

  wait {
    condition {
      type   = "Complete"
      status = "True"
    }
  }

  timeouts {
    create = "10m"
    update = "10m"
  }
}

resource "kubernetes_manifest" "opensearch_migration" {
  depends_on = [
    kubernetes_stateful_set_v1.opensearch,
  ]

  computed_fields = [
    "spec.selector",
    "spec.template.metadata.labels",
  ]

  manifest = {
    apiVersion = "batch/v1"
    kind       = "Job"
    metadata = {
      name      = local.names.opensearch_migration
      namespace = kubernetes_namespace_v1.this.metadata[0].name
      labels    = merge(local.base_labels, { app = local.names.opensearch_migration })
    }
    spec = {
      backoffLimit            = 3
      ttlSecondsAfterFinished = 300
      template = {
        metadata = {
          labels = merge(local.base_labels, { app = local.names.opensearch_migration })
        }
        spec = {
          restartPolicy = "OnFailure"
          initContainers = [
            {
              name            = "wait-for-opensearch"
              image           = var.busybox_image
              imagePullPolicy = var.image_pull_policy
              command         = ["sh", "-c", local.wait_for_opensearch]
            }
          ]
          containers = [
            {
              name            = "opensearch-migration"
              image           = local.retraced_image
              imagePullPolicy = var.image_pull_policy
              command         = ["node", "--enable-source-maps", "build/src/_db/runner-lite.js", "es"]
              envFrom = [
                {
                  configMapRef = {
                    name = kubernetes_config_map_v1.retraced_config.metadata[0].name
                  }
                },
                {
                  secretRef = {
                    name = kubernetes_secret_v1.retraced_secret.metadata[0].name
                  }
                },
              ]
            }
          ]
        }
      }
    }
  }

  wait {
    condition {
      type   = "Complete"
      status = "True"
    }
  }

  timeouts {
    create = "10m"
    update = "10m"
  }
}

resource "kubernetes_manifest" "retraced_bootstrap" {
  depends_on = [
    kubernetes_manifest.postgres_migration,
    kubernetes_manifest.opensearch_migration,
  ]

  computed_fields = [
    "spec.selector",
    "spec.template.metadata.labels",
  ]

  manifest = {
    apiVersion = "batch/v1"
    kind       = "Job"
    metadata = {
      name      = local.names.retraced_bootstrap
      namespace = kubernetes_namespace_v1.this.metadata[0].name
      labels    = merge(local.base_labels, { app = local.names.retraced_bootstrap })
    }
    spec = {
      backoffLimit            = 3
      ttlSecondsAfterFinished = 300
      template = {
        metadata = {
          labels = merge(local.base_labels, { app = local.names.retraced_bootstrap })
        }
        spec = {
          restartPolicy = "OnFailure"
          initContainers = [
            {
              name            = "wait-for-core"
              image           = var.busybox_image
              imagePullPolicy = var.image_pull_policy
              command = [
                "sh",
                "-c",
                "${local.wait_for_postgres}\n${local.wait_for_opensearch}",
              ]
            }
          ]
          containers = [
            {
              name            = "retraced-bootstrap"
              image           = local.retraced_image
              imagePullPolicy = var.image_pull_policy
              command = [
                "./build/src/retracedctl",
                "bootstrap",
                "--projectName",
                var.demo_project_name,
                "--projectId",
                var.demo_project_id,
                "--environmentId",
                var.demo_project_id,
                "--apiKey",
                var.demo_publisher_api_key,
              ]
              envFrom = [
                {
                  configMapRef = {
                    name = kubernetes_config_map_v1.retraced_config.metadata[0].name
                  }
                },
                {
                  secretRef = {
                    name = kubernetes_secret_v1.retraced_secret.metadata[0].name
                  }
                },
              ]
            }
          ]
        }
      }
    }
  }

  wait {
    condition {
      type   = "Complete"
      status = "True"
    }
  }

  timeouts {
    create = "10m"
    update = "10m"
  }
}

resource "kubernetes_deployment_v1" "retraced_api" {
  depends_on = [
    kubernetes_manifest.postgres_migration,
    kubernetes_manifest.opensearch_migration,
  ]

  wait_for_rollout = true

  metadata {
    name      = local.names.retraced_api
    namespace = kubernetes_namespace_v1.this.metadata[0].name
    labels    = merge(local.base_labels, { app = local.names.retraced_api })
  }

  spec {
    replicas = var.retraced_api_replicas

    selector {
      match_labels = {
        app = local.names.retraced_api
      }
    }

    template {
      metadata {
        labels = merge(local.base_labels, { app = local.names.retraced_api })
      }

      spec {
        init_container {
          name              = "wait-for-core"
          image             = var.busybox_image
          image_pull_policy = var.image_pull_policy
          command = [
            "sh",
            "-c",
            "${local.wait_for_postgres}\n${local.wait_for_opensearch}\n${local.wait_for_nsqd}",
          ]
        }

        container {
          name              = "retraced-api"
          image             = local.retraced_image
          image_pull_policy = var.image_pull_policy
          command           = ["node", "--enable-source-maps", "build/src/index.js"]

          env_from {
            config_map_ref {
              name = kubernetes_config_map_v1.retraced_config.metadata[0].name
            }
          }

          env_from {
            secret_ref {
              name = kubernetes_secret_v1.retraced_secret.metadata[0].name
            }
          }

          port {
            container_port = 3000
            name           = "http"
          }

          readiness_probe {
            http_get {
              path = "/auditlog"
              port = 3000
            }

            initial_delay_seconds = 10
            period_seconds        = 10
          }

          liveness_probe {
            http_get {
              path = "/auditlog"
              port = 3000
            }

            initial_delay_seconds = 20
            period_seconds        = 20
          }
        }
      }
    }
  }
}

resource "kubernetes_deployment_v1" "retraced_processor" {
  depends_on = [
    kubernetes_manifest.postgres_migration,
    kubernetes_manifest.opensearch_migration,
  ]

  wait_for_rollout = true

  metadata {
    name      = local.names.retraced_processor
    namespace = kubernetes_namespace_v1.this.metadata[0].name
    labels    = merge(local.base_labels, { app = local.names.retraced_processor })
  }

  spec {
    replicas = var.retraced_processor_replicas

    selector {
      match_labels = {
        app = local.names.retraced_processor
      }
    }

    template {
      metadata {
        labels = merge(local.base_labels, { app = local.names.retraced_processor })
      }

      spec {
        init_container {
          name              = "wait-for-core"
          image             = var.busybox_image
          image_pull_policy = var.image_pull_policy
          command = [
            "sh",
            "-c",
            "${local.wait_for_postgres}\n${local.wait_for_opensearch}\n${local.wait_for_nsqd}",
          ]
        }

        container {
          name              = "retraced-processor"
          image             = local.retraced_image
          image_pull_policy = var.image_pull_policy
          command           = ["node", "--enable-source-maps", "build/src/_processor/index.js"]

          env_from {
            config_map_ref {
              name = kubernetes_config_map_v1.retraced_config.metadata[0].name
            }
          }

          env_from {
            secret_ref {
              name = kubernetes_secret_v1.retraced_secret.metadata[0].name
            }
          }
        }
      }
    }
  }
}

resource "kubernetes_deployment_v1" "retraced_cron" {
  depends_on = [
    kubernetes_manifest.postgres_migration,
  ]

  wait_for_rollout = true

  metadata {
    name      = local.names.retraced_cron
    namespace = kubernetes_namespace_v1.this.metadata[0].name
    labels    = merge(local.base_labels, { app = local.names.retraced_cron })
  }

  spec {
    replicas = 1

    selector {
      match_labels = {
        app = local.names.retraced_cron
      }
    }

    template {
      metadata {
        labels = merge(local.base_labels, { app = local.names.retraced_cron })
      }

      spec {
        init_container {
          name              = "wait-for-core"
          image             = var.busybox_image
          image_pull_policy = var.image_pull_policy
          command = [
            "sh",
            "-c",
            "${local.wait_for_postgres}\n${local.wait_for_nsqd}",
          ]
        }

        container {
          name              = "retraced-cron"
          image             = local.retraced_image
          image_pull_policy = var.image_pull_policy
          command           = ["/usr/local/bin/retraced-auditlog-cron", "--quiet", "/crontab"]

          env_from {
            config_map_ref {
              name = kubernetes_config_map_v1.retraced_config.metadata[0].name
            }
          }

          env_from {
            secret_ref {
              name = kubernetes_secret_v1.retraced_secret.metadata[0].name
            }
          }
        }
      }
    }
  }
}

resource "kubernetes_manifest" "demo_seed" {
  count = var.enable_demo_seed_job ? 1 : 0

  depends_on = [
    kubernetes_manifest.retraced_bootstrap,
    kubernetes_deployment_v1.retraced_api,
    kubernetes_deployment_v1.retraced_processor,
  ]

  computed_fields = [
    "spec.selector",
    "spec.template.metadata.labels",
  ]

  manifest = {
    apiVersion = "batch/v1"
    kind       = "Job"
    metadata = {
      name      = local.names.demo_seed
      namespace = kubernetes_namespace_v1.this.metadata[0].name
      labels    = merge(local.base_labels, { app = local.names.demo_seed })
    }
    spec = {
      backoffLimit            = 3
      ttlSecondsAfterFinished = 300
      template = {
        metadata = {
          labels = merge(local.base_labels, { app = local.names.demo_seed })
        }
        spec = {
          restartPolicy = "OnFailure"
          initContainers = [
            {
              name            = "wait-for-retraced-api"
              image           = var.busybox_image
              imagePullPolicy = var.image_pull_policy
              command         = ["sh", "-c", local.wait_for_retraced_api]
            }
          ]
          containers = [
            {
              name            = "demo-seed"
              image           = var.demo_ui_image
              imagePullPolicy = var.image_pull_policy
              workingDir      = "/app"
              command         = ["node", "scripts/seed-demo-data.mjs"]
              envFrom = [
                {
                  configMapRef = {
                    name = kubernetes_config_map_v1.demo_config.metadata[0].name
                  }
                }
              ]
              volumeMounts = [
                {
                  name      = "demo-ui-files"
                  mountPath = "/app/server.js"
                  subPath   = "server.js"
                },
                {
                  name      = "demo-ui-files"
                  mountPath = "/app/lib/retraced-demo.mjs"
                  subPath   = "lib.retraced-demo.mjs"
                },
                {
                  name      = "demo-ui-files"
                  mountPath = "/app/scripts/seed-demo-data.mjs"
                  subPath   = "scripts.seed-demo-data.mjs"
                },
              ]
            }
          ]
          volumes = [
            {
              name = "demo-ui-files"
              configMap = {
                name = kubernetes_config_map_v1.demo_ui_files.metadata[0].name
              }
            }
          ]
        }
      }
    }
  }

  wait {
    condition {
      type   = "Complete"
      status = "True"
    }
  }

  timeouts {
    create = "10m"
    update = "10m"
  }
}

resource "kubernetes_deployment_v1" "demo_ui" {
  depends_on = [
    kubernetes_manifest.retraced_bootstrap,
    kubernetes_deployment_v1.retraced_api,
  ]

  wait_for_rollout = true

  metadata {
    name      = local.names.demo_ui
    namespace = kubernetes_namespace_v1.this.metadata[0].name
    labels    = merge(local.base_labels, { app = local.names.demo_ui })
  }

  spec {
    replicas = var.demo_ui_replicas

    selector {
      match_labels = {
        app = local.names.demo_ui
      }
    }

    template {
      metadata {
        labels = merge(local.base_labels, { app = local.names.demo_ui })
      }

      spec {
        init_container {
          name              = "wait-for-retraced-api"
          image             = var.busybox_image
          image_pull_policy = var.image_pull_policy
          command           = ["sh", "-c", local.wait_for_retraced_api]
        }

        container {
          name              = "demo-ui"
          image             = var.demo_ui_image
          image_pull_policy = var.image_pull_policy
          working_dir       = "/app"
          command           = ["node", "server.js"]

          env_from {
            config_map_ref {
              name = kubernetes_config_map_v1.demo_config.metadata[0].name
            }
          }

          port {
            container_port = 4000
            name           = "http"
          }

          readiness_probe {
            http_get {
              path = "/"
              port = 4000
            }

            initial_delay_seconds = 5
            period_seconds        = 10
          }

          liveness_probe {
            http_get {
              path = "/"
              port = 4000
            }

            initial_delay_seconds = 15
            period_seconds        = 20
          }

          volume_mount {
            name       = "demo-ui-files"
            mount_path = "/app/server.js"
            sub_path   = "server.js"
          }

          volume_mount {
            name       = "demo-ui-files"
            mount_path = "/app/lib/retraced-demo.mjs"
            sub_path   = "lib.retraced-demo.mjs"
          }

          volume_mount {
            name       = "demo-ui-files"
            mount_path = "/app/public/index.html"
            sub_path   = "public.index.html"
          }

          volume_mount {
            name       = "demo-ui-files"
            mount_path = "/app/public/app.js"
            sub_path   = "public.app.js"
          }

          volume_mount {
            name       = "demo-ui-files"
            mount_path = "/app/public/styles.css"
            sub_path   = "public.styles.css"
          }
        }

        volume {
          name = "demo-ui-files"

          config_map {
            name = kubernetes_config_map_v1.demo_ui_files.metadata[0].name
          }
        }
      }
    }
  }
}

resource "kubernetes_ingress_v1" "demo_ui" {
  count = var.ingress_enabled ? 1 : 0

  depends_on = [
    kubernetes_service_v1.demo_ui,
  ]

  metadata {
    name        = local.names.ingress
    namespace   = kubernetes_namespace_v1.this.metadata[0].name
    labels      = merge(local.base_labels, { app = local.names.demo_ui })
    annotations = var.ingress_annotations
  }

  spec {
    ingress_class_name = var.ingress_class_name

    rule {
      host = var.ingress_host

      http {
        path {
          path      = "/"
          path_type = "Prefix"

          backend {
            service {
              name = kubernetes_service_v1.demo_ui.metadata[0].name

              port {
                number = 4000
              }
            }
          }
        }
      }
    }
  }
}
