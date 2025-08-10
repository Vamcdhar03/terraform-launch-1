provider "aws" {
  region = "us-east-1"
}

# Get latest Amazon Linux 2 AMI
data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }
}

# Get default VPC
data "aws_vpc" "default" {
  default = true
}

# Create Security Group
resource "aws_security_group" "one" {
  name        = "jenkins-sg"
  description = "Allow SSH, HTTP and Jenkins"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# Launch EC2 Instance with Jenkins, Terraform, and httpd
resource "aws_instance" "one" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = "t2.micro"
  vpc_security_group_ids = [aws_security_group.one.id]
  key_name               = "kopsn.virginia"  # Change to your key pair name

  user_data = <<-EOF
#!/bin/bash
yum update -y

# Install Java 17 (OpenJDK 17) using amazon-linux-extras
amazon-linux-extras enable corretto17
yum clean metadata
yum install -y java-17-amazon-corretto-devel

# Set JAVA_HOME environment variable system-wide
echo "export JAVA_HOME=/usr/lib/jvm/java-17-amazon-corretto" >> /etc/profile.d/java.sh
echo "export PATH=\$JAVA_HOME/bin:\$PATH" >> /etc/profile.d/java.sh
chmod +x /etc/profile.d/java.sh
source /etc/profile.d/java.sh

# Verify java version (optional)
java -version

# Install Jenkins
wget -O /etc/yum.repos.d/jenkins.repo https://pkg.jenkins.io/redhat-stable/jenkins.repo
rpm --import https://pkg.jenkins.io/redhat-stable/jenkins.io.key
yum install -y jenkins

# Enable and start Jenkins service
systemctl enable jenkins
systemctl start jenkins

# Install httpd (Apache)
yum install -y httpd
systemctl enable httpd
systemctl start httpd

# Install yum-utils and add HashiCorp repo for Terraform
yum install -y yum-utils
yum-config-manager --add-repo https://rpm.releases.hashicorp.com/AmazonLinux/hashicorp.repo
yum install -y terraform

# (Optional) Check terraform version
terraform -version


            EOF

  tags = {
    Name = "Jenkins-server"
  }
}

# Output Jenkins URL
output "jenkins_url" {
  value = "http://${aws_instance.one.public_ip}:8080"
}
