output "alb_dns_name" {
  value = aws_lb.mi-alb.dns_name
}

output "alb_url_productos" {
  value = "http://${aws_lb.mi-alb.dns_name}/productos"
}

output "alb_url_health" {
  value = "http://${aws_lb.mi-alb.dns_name}/health"
}

output "rds_endpoint" {
  value = aws_db_instance.mi-rds-postgres.endpoint
}

output "instancias_ids" {
  value = aws_instance.instancias_elb[*].id
}

output "instancias_zonas" {
  value = aws_instance.instancias_elb[*].availability_zone
}

output "instancias_private_ip" {
  value = aws_instance.instancias_elb[*].private_ip
}

output "instancias_public_ip" {
  value = aws_instance.instancias_elb[*].public_ip
}
