resource "aws_instance" "vegeta" {
  ami                  = data.aws_ami.ubuntu.id
  instance_type        = "c8i.large"
  subnet_id            = data.aws_subnets.private.ids[0]
  iam_instance_profile = "LabInstanceProfile"

  user_data = <<-EOF
    #!/bin/bash
    curl -L https://github.com/tsenart/vegeta/releases/download/v12.13.0/vegeta_12.13.0_linux_amd64.tar.gz | tar xz -C /usr/local/bin vegeta
  EOF

  tags = {
    Name = "vegeta"
  }
}
