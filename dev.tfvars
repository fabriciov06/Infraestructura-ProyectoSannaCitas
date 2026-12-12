entorno           = "dev"
task_cpu          = 256
task_memory       = 512
min_tasks         = 1
max_tasks         = 1
enable_scaling    = false
db_instance_class = "db.t4g.micro"
db_multi_az       = false
db_backup_days    = 1

# Primera etapa: infraestructura, sin ejecutar contenedores sin imagen.
deploy_app           = false
enable_notifications = false
