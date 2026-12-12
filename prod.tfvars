entorno           = "prod"
task_cpu          = 512
task_memory       = 1024
min_tasks         = 2
max_tasks         = 4
enable_scaling    = true
db_instance_class = "db.t4g.small"
db_multi_az       = true
db_backup_days    = 7

# Completar mediante variables locales antes de planificar producción.
# domain_name y hosted_zone_id son obligatorios.
# Activar después de publicar la imagen y verificar SES.
deploy_app           = false
enable_notifications = false
