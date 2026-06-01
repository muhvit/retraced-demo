variable "namespace" {
  description = "Kubernetes namespace for the deployment."
  type        = string
}

variable "environment_name" {
  description = "Logical environment name used in labels and naming."
  type        = string
}

variable "retraced_image_tag" {
  description = "Retraced container image tag."
  type        = string
  default     = "1.13.1"
}

variable "demo_ui_image" {
  description = "Base image used to run the checked-in demo UI files."
  type        = string
  default     = "node:20-alpine"
}

variable "busybox_image" {
  description = "Utility image used by init containers while waiting for dependencies."
  type        = string
  default     = "busybox:1.36"
}

variable "image_pull_policy" {
  description = "Image pull policy for all containers."
  type        = string
  default     = "IfNotPresent"
}

variable "admin_root_token" {
  description = "Retraced admin root token."
  type        = string
  sensitive   = true
}

variable "hmac_secret_admin" {
  description = "HMAC secret used for admin token signing."
  type        = string
  sensitive   = true
}

variable "hmac_secret_viewer" {
  description = "HMAC secret used for viewer token signing."
  type        = string
  sensitive   = true
}

variable "postgres_user" {
  description = "Postgres username."
  type        = string
  default     = "retraced"
}

variable "postgres_password" {
  description = "Postgres password."
  type        = string
  default     = "password"
  sensitive   = true
}

variable "postgres_database" {
  description = "Postgres database name."
  type        = string
  default     = "retraced"
}

variable "log_level" {
  description = "Application log level."
  type        = string
  default     = "info"
}

variable "pg_search" {
  description = "Optional Retraced PG_SEARCH setting."
  type        = string
  default     = ""
}

variable "retraced_api_base" {
  description = "Public base URL used by Retraced. Leave empty to use the internal service URL."
  type        = string
  default     = ""
}

variable "demo_project_id" {
  description = "Demo project id used by bootstrap and publisher calls."
  type        = string
  default     = "dev"
}

variable "demo_project_name" {
  description = "Display name used during bootstrap."
  type        = string
  default     = "dev"
}

variable "demo_publisher_api_key" {
  description = "Publisher API key for demo event ingestion."
  type        = string
  default     = "dev"
  sensitive   = true
}

variable "demo_group_id" {
  description = "Demo tenant group id."
  type        = string
  default     = "acme-co"
}

variable "demo_group_name" {
  description = "Demo tenant group name."
  type        = string
  default     = "Acme Co"
}

variable "demo_viewer_actor_id" {
  description = "Viewer actor id used by the demo UI."
  type        = string
  default     = "auditor@acme-co.demo"
}

variable "demo_view_log_action" {
  description = "Action name recorded when the audit log is viewed."
  type        = string
  default     = "demo.auditlog.view"
}

variable "demo_ui_files" {
  description = "Checked-in demo UI source files that should be mounted into the demo-ui and demo-seed pods."
  type        = map(string)
}

variable "storage_class_name" {
  description = "StorageClass name used by PVC-backed workloads."
  type        = string
  default     = null
}

variable "postgres_storage_size" {
  description = "Requested Postgres PVC size."
  type        = string
  default     = "8Gi"
}

variable "elasticsearch_storage_size" {
  description = "Requested Elasticsearch PVC size."
  type        = string
  default     = "10Gi"
}

variable "nsqd_storage_size" {
  description = "Requested NSQD PVC size."
  type        = string
  default     = "2Gi"
}

variable "retraced_api_replicas" {
  description = "Replica count for the Retraced API deployment."
  type        = number
  default     = 2
}

variable "retraced_processor_replicas" {
  description = "Replica count for the Retraced processor deployment."
  type        = number
  default     = 2
}

variable "demo_ui_replicas" {
  description = "Replica count for the demo UI deployment."
  type        = number
  default     = 2
}

variable "enable_demo_seed_job" {
  description = "Whether to run the sample demo seed job."
  type        = bool
  default     = true
}

variable "ingress_enabled" {
  description = "Whether to expose the demo UI through an Ingress."
  type        = bool
  default     = true
}

variable "ingress_host" {
  description = "Host name used by the demo UI ingress."
  type        = string
  default     = "retraced-demo.localhost"
}

variable "ingress_class_name" {
  description = "IngressClass name to target."
  type        = string
  default     = "traefik"
}

variable "ingress_annotations" {
  description = "Optional ingress annotations."
  type        = map(string)
  default     = {}
}
