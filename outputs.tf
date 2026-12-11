output "alb_dns_name" {
  value = aws_lb.alb.dns_name
}

output "netdata_url" {
  value = "http://${aws_lb.alb.dns_name}:8080"
}
