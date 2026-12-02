output "app_subnet_ids" {
  value      = aws_subnet.app[*].id
  depends_on = [aws_vpc_endpoint.interface, aws_vpc_endpoint.s3, aws_route_table_association.app, aws_vpc_security_group_egress_rule.app_to_s3, aws_vpc_security_group_egress_rule.app_to_endpoints, aws_vpc_security_group_ingress_rule.endpoint_from_app]
}
output "db_subnet_ids" {
  value      = aws_subnet.db[*].id
  depends_on = [aws_route_table_association.db]
}
output "app_sg_id" {
  value = aws_security_group.app.id
}
output "db_sg_id" {
  value = aws_security_group.db.id
  depends_on = [aws_vpc_security_group_ingress_rule.db_from_app, aws_vpc_security_group_egress_rule.app_to_db]
}
output "target_group_arn" {
  value      = aws_lb_target_group.app.arn
  depends_on = [aws_lb_listener.http_dev, aws_lb_listener.https, aws_vpc_security_group_ingress_rule.app_from_alb, aws_vpc_security_group_egress_rule.alb_to_app]
}
output "alb_dns_name" {
  value = aws_lb.main.dns_name
}
output "alb_arn_suffix" {
  value = aws_lb.main.arn_suffix
}
output "target_arn_suffix" {
  value = aws_lb_target_group.app.arn_suffix
}
