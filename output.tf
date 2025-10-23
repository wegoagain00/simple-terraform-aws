
output "loadbalancerdns" {
  value = aws_lb.alb_tf.dns_name
}
