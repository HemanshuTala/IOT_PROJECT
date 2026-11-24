# Dockerfile for Smart Vision Goggles Express Backend with Moondream AI support
FROM node:20-slim

# Install Python and dependencies for Moondream AI runner
RUN apt-get update && apt-get install -y --no-install-recommends \
    python3 \
    python3-pip \
    python3-venv \
    curl \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

# Install Node.js dependencies
COPY package*.json ./
RUN npm install --production

# Install Python dependencies for AI inference
RUN pip3 install --no-cache-dir --break-system-packages \
    pillow \
    requests

# Copy project files
COPY . .

# Set environment
ENV PORT=5000
ENV NODE_ENV=production
ENV PYTHON_EXECUTABLE=python3

EXPOSE 5000

CMD ["node", "server.js"]
