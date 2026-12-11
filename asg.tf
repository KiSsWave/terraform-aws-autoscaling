resource "aws_security_group" "asg" {
  name   = var.app_name
  vpc_id = data.aws_vpc.vpc.id

  tags = {
    Name = var.app_name
  }
}

resource "aws_security_group_rule" "asg_app_in" {
  type                     = "ingress"
  security_group_id        = aws_security_group.asg.id
  protocol                 = "tcp"
  from_port                = var.app_port
  to_port                  = var.app_port
  source_security_group_id = aws_security_group.alb.id
}

resource "aws_security_group_rule" "asg_netdata_in" {
  type                     = "ingress"
  security_group_id        = aws_security_group.asg.id
  protocol                 = "tcp"
  from_port                = 19999
  to_port                  = 19999
  source_security_group_id = aws_security_group.alb.id
}

resource "aws_security_group_rule" "asg_all_out" {
  type              = "egress"
  security_group_id = aws_security_group.asg.id
  protocol          = "-1"
  from_port         = 0
  to_port           = 0
  cidr_blocks       = ["0.0.0.0/0"]
}

resource "aws_launch_template" "asg" {
  name_prefix            = "${var.app_name}-lt-"
  image_id               = data.aws_ami.ubuntu.id
  instance_type          = "t3.micro"
  vpc_security_group_ids = [aws_security_group.asg.id]

  user_data = base64encode(<<-EOF
    #!/bin/bash
    apt-get update
    apt-get install -y nginx netdata
    sed -i 's/80 default_server/${var.app_port} default_server/' /etc/nginx/sites-enabled/default
    sed -i 's/127.0.0.1/0.0.0.0/' /etc/netdata/netdata.conf
    systemctl restart nginx netdata
    curl -L https://github.com/Lowess/restaurant-landingpage/archive/v1.0.0.tar.gz --output /tmp/web.tar.gz
    tar xzf /tmp/web.tar.gz --strip 1 -C /var/www/html
    rm -f /tmp/web.tar.gz
  EOF
  )
}

resource "aws_autoscaling_group" "asg" {
  name                = var.app_name
  min_size            = 1
  max_size            = 2
  vpc_zone_identifier = data.aws_subnets.private.ids
  target_group_arns   = [aws_lb_target_group.http.arn, aws_lb_target_group.netdata.arn]
  health_check_type   = "ELB"

  launch_template {
    id      = aws_launch_template.asg.id
    version = "$Latest"
  }

  tag {
    key                 = "Name"
    value               = var.app_name
    propagate_at_launch = true
  }
}

resource "aws_autoscaling_policy" "up" {
  name                   = "${var.app_name}-up"
  autoscaling_group_name = aws_autoscaling_group.asg.name
  adjustment_type        = "ChangeInCapacity"
  scaling_adjustment     = 1
}

resource "aws_autoscaling_policy" "down" {
  name                   = "${var.app_name}-down"
  autoscaling_group_name = aws_autoscaling_group.asg.name
  adjustment_type        = "ChangeInCapacity"
  scaling_adjustment     = -1
}

resource "aws_cloudwatch_metric_alarm" "cpu_high" {
  alarm_name          = "${var.app_name}-cpu-high"
  namespace           = "AWS/EC2"
  metric_name         = "CPUUtilization"
  statistic           = "Average"
  period              = 300
  evaluation_periods  = 2
  comparison_operator = "GreaterThanOrEqualToThreshold"
  threshold           = 30
  alarm_actions       = [aws_autoscaling_policy.up.arn]

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.asg.name
  }
}

resource "aws_cloudwatch_metric_alarm" "cpu_low" {
  alarm_name          = "${var.app_name}-cpu-low"
  namespace           = "AWS/EC2"
  metric_name         = "CPUUtilization"
  statistic           = "Average"
  period              = 300
  evaluation_periods  = 2
  comparison_operator = "LessThanThreshold"
  threshold           = 10
  alarm_actions       = [aws_autoscaling_policy.down.arn]

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.asg.name
  }
}
