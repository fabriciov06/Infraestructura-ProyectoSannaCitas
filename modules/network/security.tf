# ============================================================
# SECURITY GROUPS Y REGLAS DE RED
# ============================================================

resource "aws_default_security_group" "restringido" {
  vpc_id = aws_vpc.main.id

  ingress = []
  egress  = []

  tags = { Name = "${var.prefix}-default-restringido" }
}

resource "aws_security_group" "alb" {
  name        = "${var.prefix}-alb"
  description = "Entrada web publica"
  vpc_id      = aws_vpc.main.id
}

resource "aws_security_group" "app" {
  name        = "${var.prefix}-app"
  description = "Contenedores con entrada exclusiva desde el ALB"
  vpc_id      = aws_vpc.main.id
}

resource "aws_security_group" "db" {
  name        = "${var.prefix}-db"
  description = "PostgreSQL privado"
  vpc_id      = aws_vpc.main.id
}

resource "aws_vpc_security_group_ingress_rule" "web" {
  for_each          = var.https ? toset(["80", "443"]) : toset(["80"])
  security_group_id = aws_security_group.alb.id
  description       = "Acceso web"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = tonumber(each.value)
  to_port           = tonumber(each.value)
}

resource "aws_vpc_security_group_egress_rule" "alb_to_app" {
  description                  = "Salida del ALB hacia la API"
  security_group_id            = aws_security_group.alb.id
  referenced_security_group_id = aws_security_group.app.id
  ip_protocol                  = "tcp"
  from_port                    = var.app_port
  to_port                      = var.app_port
}

resource "aws_vpc_security_group_ingress_rule" "app_from_alb" {
  description                  = "Entrada a la API desde el ALB"
  security_group_id            = aws_security_group.app.id
  referenced_security_group_id = aws_security_group.alb.id
  ip_protocol                  = "tcp"
  from_port                    = var.app_port
  to_port                      = var.app_port
}

resource "aws_vpc_security_group_egress_rule" "app_to_db" {
  description                  = "Salida de la API hacia PostgreSQL"
  security_group_id            = aws_security_group.app.id
  referenced_security_group_id = aws_security_group.db.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}

resource "aws_vpc_security_group_ingress_rule" "db_from_app" {
  description                  = "Entrada a PostgreSQL desde la API"
  security_group_id            = aws_security_group.db.id
  referenced_security_group_id = aws_security_group.app.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
}
# Solo salida HTTPS a servicios AWS y dependencias de la aplicación.

resource "aws_vpc_security_group_egress_rule" "salida_https" {
  security_group_id = aws_security_group.app.id
  description       = "Salida HTTPS de ECS"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

# El endpoint gateway de S3 no tiene cargo por hora ni procesamiento.
