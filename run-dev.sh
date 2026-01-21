#!/bin/bash

# Development server script for Laravel PHP
# This script clears caches and starts the development server

echo "Clearing Laravel caches..."
php artisan config:clear 2>/dev/null || true
php artisan route:clear 2>/dev/null || true
php artisan view:clear 2>/dev/null || true
php artisan cache:clear 2>/dev/null || true

echo "Starting Laravel development server on port 3000..."
php artisan serve --port=3000

