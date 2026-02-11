#!/bin/bash

# run.sh - Run SWCCG rules application server

set -e  # Exit on any error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
VENV_DIR="venv"
DB_NAME="swccg_rules"

# Helper functions
log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_step() {
    echo -e "${BLUE}[STEP]${NC} $1"
}

# Cleanup function (runs on exit)
cleanup() {
    local exit_code=$?
    
    log_step "Shutting down server..."
    
    # Deactivate virtual environment if active
    if [ -n "$VIRTUAL_ENV" ]; then
        log_info "Deactivating virtual environment..."
        deactivate || true
    fi
    
    if [ $exit_code -eq 0 ]; then
        log_info "Server stopped successfully"
    else
        log_error "Server stopped with error code $exit_code"
    fi
    
    exit $exit_code
}

# Set trap to run cleanup on exit, interrupt, or termination
trap cleanup EXIT INT TERM

# Check if virtual environment exists
check_venv() {
    log_step "Checking virtual environment..."
    
    if [ ! -d "$VENV_DIR" ]; then
        log_error "Virtual environment not found at '$VENV_DIR'"
        log_info "Please run ./setup.sh first to set up the environment"
        exit 1
    fi
    
    log_info "Virtual environment found"
}

# Check if database exists
check_database() {
    log_step "Checking database..."
    
    if ! command -v psql &> /dev/null; then
        log_error "PostgreSQL is not installed"
        log_info "Please run ./setup.sh first"
        exit 1
    fi
    
    # Check if PostgreSQL service is running
    if systemctl is-active --quiet postgresql 2>/dev/null; then
        log_info "PostgreSQL service is running"
    elif systemctl is-active --quiet postgresql-* 2>/dev/null; then
        log_info "PostgreSQL service is running"
    elif brew services list 2>/dev/null | grep -q "postgresql.*started"; then
        log_info "PostgreSQL service is running (Homebrew)"
    else
        log_warn "PostgreSQL service may not be running"
        log_info "Starting PostgreSQL..."
        
        # Try to start PostgreSQL
        if command -v systemctl &> /dev/null; then
            sudo systemctl start postgresql || log_warn "Could not start PostgreSQL automatically"
        elif command -v brew &> /dev/null; then
            brew services start postgresql || log_warn "Could not start PostgreSQL automatically"
        fi
    fi
    
    # Check if database exists
    if ! psql -lqt | cut -d \| -f 1 | grep -qw "$DB_NAME"; then
        log_error "Database '$DB_NAME' not found"
        log_info "Please run ./setup.sh first to create the database"
        exit 1
    fi
    
    log_info "Database '$DB_NAME' exists"
}

# Check if main application file exists
check_application() {
    log_step "Checking application files..."
    
    if [ ! -f "src/main_gradio_interface.py" ]; then
        log_error "src/main_gradio_interface.py not found"
        exit 1
    fi
    
    log_info "Application files found"
}

# Activate virtual environment
activate_venv() {
    log_step "Activating virtual environment..."
    
    source "$VENV_DIR/bin/activate" || {
        log_error "Failed to activate virtual environment"
        exit 1
    }
    
    log_info "Virtual environment activated"
}

# Run the application
run_server() {
    log_step "Starting Gradio server..."
    echo ""
    log_info "Press Ctrl+C to stop the server"
    echo ""
    echo "========================================="
    
    python3 src/main_gradio_interface.py || {
        log_error "Server failed to start"
        exit 1
    }
}

# Main execution
main() {
    echo "========================================="
    echo " SWCCG Rules Application Server"
    echo "========================================="
    echo ""
    
    # Pre-flight checks
    check_venv
    check_database
    check_application
    
    # Run
    activate_venv
    run_server
    
    # Cleanup happens automatically via trap
}

# Run main function
main