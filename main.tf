    provider "aws" {
      region = "us-east-1"
    }
    
    resource "aws_security_group" "sg-ec2" {
      name        = "sg_ec2_examen_kp"
      description = "SG de Instancias"
      vpc_id      = "vpc-0478126e7e1a4196b"
    }
    
    resource "aws_security_group" "sg-elb" {
      name        = "sg_elb_examen_kp"
      description = "SG de ELB"
      vpc_id      = "vpc-0478126e7e1a4196b"
    }
    
    resource "aws_vpc_security_group_ingress_rule" "entrada_http_alb" {
      security_group_id = aws_security_group.sg-elb.id
      ip_protocol       = "tcp"
      from_port         = 80
      to_port           = 80
      cidr_ipv4         = "0.0.0.0/0"
    }
    
    resource "aws_vpc_security_group_egress_rule" "salida_alb_ec2" {
      security_group_id            = aws_security_group.sg-elb.id
      ip_protocol                  = "tcp"
      from_port                    = 80
      to_port                      = 80
      referenced_security_group_id = aws_security_group.sg-ec2.id
    }
    
    resource "aws_vpc_security_group_ingress_rule" "entrada_ec2_alb" {
      security_group_id            = aws_security_group.sg-ec2.id
      ip_protocol                  = "tcp"
      from_port                    = 80
      to_port                      = 80
      referenced_security_group_id = aws_security_group.sg-elb.id
    }
    
    resource "aws_vpc_security_group_egress_rule" "salida_http_ec2" {
      security_group_id = aws_security_group.sg-ec2.id
      ip_protocol       = "-1"
      cidr_ipv4         = "0.0.0.0/0"
    }
    
    resource "aws_lb" "alb" {
      name               = "alb-examen-kp"
      internal           = false
      load_balancer_type = "application"
      ip_address_type    = "ipv4"
      security_groups    = [aws_security_group.sg-elb.id]
      subnets            = ["subnet-067cc818a55b87b47", "subnet-087f486189810f184",
      "subnet-08923e9f24d3f6747", "subnet-0d4b459e1b32d4111", "subnet-04d08b3be3a849c04",
      "subnet-0d6e03ef15c41f8aa"]
    
      tags = {
        Name = "alb-examen-kp"
      }
    }
    
    resource "aws_lb_target_group" "tg_general" {
      name                          = "tg-general-examen-kp"
      port                          = 80
      vpc_id                        = "vpc-0478126e7e1a4196b"
      protocol                      = "HTTP"
      protocol_version              = "HTTP1"
      load_balancing_algorithm_type = "round_robin"
    
      health_check {
        enabled             = true
        protocol            = "HTTP"
        port                = "80"
        path                = "/health.html"
        healthy_threshold   = 3
        unhealthy_threshold = 3
        timeout             = 5
        interval            = 30
        matcher             = "200"
      }
    
      tags = {
        Name = "tg-general-examen-kp"
      }
    }
    
    resource "aws_lb_target_group_attachment" "att_general" {
      count            = 3
      target_group_arn = aws_lb_target_group.tg_general.arn
      target_id        = aws_instance.web[count.index].id
      port             = 80
    }
    
    resource "aws_lb_listener" "http" {
      load_balancer_arn = aws_lb.alb.arn
      port              = 80
      protocol          = "HTTP"
    
      default_action {
        type             = "forward"
        target_group_arn = aws_lb_target_group.tg_general.arn
      }
    }
    
    resource "aws_instance" "web" {
      count                  = 3
      ami                    = "ami-00be561c77abfcb70"
      instance_type          = "t3.micro"
      key_name               = "mi-primera-llaves-kp"
      subnet_id              = ["subnet-067cc818a55b87b47", "subnet-087f486189810f184",
      "subnet-08923e9f24d3f6747"][count.index]
      vpc_security_group_ids = [aws_security_group.sg-ec2.id]
    
      user_data = <<-EOT
        #!/bin/bash
        dnf update -y
        dnf install -y git httpd
        systemctl start httpd
        systemctl enable httpd
    
        git clone https://github.com/edison-89/app-web-cloud.git /tmp/aplicacion
        cp -r /tmp/aplicacion/. /var/www/html/
    
        sed -i "s/HOSTNAME/$(hostname)/g" /var/www/html/index.html
        echo "OK" > /var/www/html/health.html
      EOT
    
      tags = {
        Name = "instancia-examen-${count.index + 1}"
      }
    }
    
    output "alb_dns_name" {
      value = aws_lb.alb.dns_name
    }