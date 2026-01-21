#!/bin/bash

# Deploy to EC2 Instance
# Usage: ./deploy-to-ec2.sh
# Environment variables:
#   EC2_HOST - EC2 instance IP or hostname (required)
#   EC2_USER - SSH username (default: ec2-user)
#   EC2_SSH_KEY - Path to SSH private key (required)
#   EC2_DEPLOY_PATH - Deployment directory on EC2 (default: ~/library-manager-php)

set -e  # Exit on error

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
EC2_HOST=${EC2_HOST:-"ec2-47-129-31-128.ap-southeast-1.compute.amazonaws.com"}
EC2_USER=${EC2_USER:-"ubuntu"}
EC2_SSH_KEY=${EC2_SSH_KEY:-"gigafit.pem"}
EC2_DEPLOY_PATH=${EC2_DEPLOY_PATH:-"~/library-manager-php"}

# Validation
if [ -z "$EC2_HOST" ]; then
    echo -e "${RED}Error: EC2_HOST environment variable is required.${NC}"
    echo "Example: export EC2_HOST=ec2-12-34-56-78.compute-1.amazonaws.com"
    exit 1
fi

# Expand tilde and resolve relative paths for SSH key
if [[ "$EC2_SSH_KEY" == ~* ]]; then
    EC2_SSH_KEY="${EC2_SSH_KEY/#\~/$HOME}"
fi
if [ ! -f "$EC2_SSH_KEY" ] && [ -f "${PWD}/${EC2_SSH_KEY}" ]; then
    EC2_SSH_KEY="${PWD}/${EC2_SSH_KEY}"
fi

if [ -z "$EC2_SSH_KEY" ] || [ ! -f "$EC2_SSH_KEY" ]; then
    echo -e "${RED}Error: SSH key file not found: ${EC2_SSH_KEY}${NC}"
    echo "Please set EC2_SSH_KEY environment variable:"
    echo "  export EC2_SSH_KEY=~/.ssh/your-key.pem"
    echo "Or place the key file in the current directory and set:"
    echo "  export EC2_SSH_KEY=./your-key.pem"
    exit 1
fi

# Set correct permissions for SSH key
chmod 400 "$EC2_SSH_KEY" 2>/dev/null || {
    echo -e "${YELLOW}Warning: Could not set permissions on SSH key. Trying anyway...${NC}"
}

# Resolve absolute path for SSH key
EC2_SSH_KEY=$(cd "$(dirname "$EC2_SSH_KEY")" && pwd)/$(basename "$EC2_SSH_KEY")

SSH_OPTS="-i ${EC2_SSH_KEY} -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=10"

echo -e "${GREEN}Deploying to EC2: ${EC2_USER}@${EC2_HOST}${NC}"
echo -e "${YELLOW}Using SSH key: ${EC2_SSH_KEY}${NC}"

# Test SSH connection with verbose output on failure
echo -e "${YELLOW}Testing SSH connection...${NC}"
SSH_OUTPUT=$(ssh $SSH_OPTS "${EC2_USER}@${EC2_HOST}" "echo 'Connection successful'" 2>&1)
SSH_EXIT_CODE=$?

if [ $SSH_EXIT_CODE -ne 0 ]; then
    echo -e "${RED}Error: Cannot connect to EC2 instance.${NC}"
    echo -e "${YELLOW}SSH Error Output:${NC}"
    echo "$SSH_OUTPUT"
    echo ""
    echo "Please check:"
    echo "  - EC2_HOST is correct: ${EC2_HOST}"
    echo "  - EC2_USER is correct: ${EC2_USER} (ec2-user for Amazon Linux, ubuntu for Ubuntu, root for some instances)"
    echo "  - SSH key exists and is readable: ${EC2_SSH_KEY}"
    echo "  - SSH key has correct permissions (chmod 400)"
    echo "  - Security group allows SSH (port 22) from your IP"
    echo "  - Instance is running and accessible"
    echo ""
    echo "Try connecting manually:"
    echo "  ssh -i ${EC2_SSH_KEY} ${EC2_USER}@${EC2_HOST}"
    exit 1
fi

echo -e "${GREEN}SSH connection successful!${NC}"

# Check if Docker is installed on EC2
echo -e "${YELLOW}Checking Docker installation on EC2...${NC}"
if ! ssh $SSH_OPTS "${EC2_USER}@${EC2_HOST}" "command -v docker" > /dev/null 2>&1; then
    echo -e "${RED}Error: Docker is not installed on EC2 instance.${NC}"
    echo "Please install Docker first:"
    echo "  For Amazon Linux: sudo yum install docker -y && sudo systemctl start docker"
    echo "  For Ubuntu: sudo apt-get update && sudo apt-get install docker.io -y"
    exit 1
fi

# Check if docker-compose is installed
if ! ssh $SSH_OPTS "${EC2_USER}@${EC2_HOST}" "command -v docker-compose" > /dev/null 2>&1; then
    echo -e "${YELLOW}docker-compose not found. Installing...${NC}"
    ssh $SSH_OPTS "${EC2_USER}@${EC2_HOST}" "sudo curl -L \"https://github.com/docker/compose/releases/latest/download/docker-compose-\$(uname -s)-\$(uname -m)\" -o /usr/local/bin/docker-compose && sudo chmod +x /usr/local/bin/docker-compose"
fi

# Create deployment directory
echo -e "${YELLOW}Creating deployment directory...${NC}"
ssh $SSH_OPTS "${EC2_USER}@${EC2_HOST}" "mkdir -p ${EC2_DEPLOY_PATH}"

# Copy docker-compose file
echo -e "${YELLOW}Copying docker-compose.prod.yml...${NC}"
scp $SSH_OPTS docker-compose.prod.yml "${EC2_USER}@${EC2_HOST}:${EC2_DEPLOY_PATH}/"

# Check if .env file exists locally
if [ -f ".env" ]; then
    echo -e "${YELLOW}Copying .env file...${NC}"
    scp $SSH_OPTS .env "${EC2_USER}@${EC2_HOST}:${EC2_DEPLOY_PATH}/"
else
    echo -e "${YELLOW}Warning: .env file not found locally.${NC}"
    echo "Make sure to create .env file on EC2 with required environment variables."
fi

# Deploy on EC2
echo -e "${YELLOW}Deploying application on EC2...${NC}"
ssh $SSH_OPTS "${EC2_USER}@${EC2_HOST}" "cd ${EC2_DEPLOY_PATH} && \
    echo 'Pulling latest Docker image...' && \
    docker-compose -f docker-compose.prod.yml pull && \
    echo 'Stopping existing containers...' && \
    docker-compose -f docker-compose.prod.yml down || true && \
    echo 'Starting containers...' && \
    docker-compose -f docker-compose.prod.yml up -d && \
    echo 'Checking container status...' && \
    docker-compose -f docker-compose.prod.yml ps"

echo -e "${GREEN}Deployment complete!${NC}"
echo -e "Application should be running at: ${GREEN}https://php-api.gigafit.space${NC}"
echo -e "To view logs: ${GREEN}ssh ${EC2_USER}@${EC2_HOST} 'cd ${EC2_DEPLOY_PATH} && docker-compose -f docker-compose.prod.yml logs -f'${NC}"

