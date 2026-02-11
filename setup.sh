#!/bin/bash

# setup.sh - Setup SWCCG rules application and database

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
REQUIREMENTS_FILE="requirements.txt"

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
    
    # Deactivate virtual environment if active
    if [ -n "$VIRTUAL_ENV" ]; then
        log_info "Deactivating virtual environment..."
        deactivate 2>/dev/null || true
    fi
    
    if [ $exit_code -eq 0 ]; then
        log_info "Setup completed successfully!"
        echo ""
        log_info "Next steps:"
        log_info "  Run the server with: ./run.sh"
    else
        log_error "Setup failed with error code $exit_code"
    fi
    
    exit $exit_code
}

# Set trap to run cleanup on exit, interrupt, or termination
trap cleanup EXIT INT TERM

# Check if Python 3 is installed
check_python() {
    log_step "Checking Python installation..."
    
    if ! command -v python3 &> /dev/null; then
        log_error "Python 3 is not installed. Please install Python 3 first."
        exit 1
    fi
    
    PYTHON_VERSION=$(python3 --version | awk '{print $2}')
    log_info "Found Python $PYTHON_VERSION"
}

# Check if PostgreSQL is installed and running
check_postgresql() {
    log_step "Checking PostgreSQL installation..."
    
    # Check if psql command exists
    if ! command -v psql &> /dev/null; then
        log_error "PostgreSQL is not installed."
        log_info "Please install PostgreSQL first:"
        log_info "  Ubuntu/Debian: sudo apt-get install postgresql"
        log_info "  macOS: brew install postgresql"
        log_info "  Or run: sudo ./install-postgres.sh"
        exit 1
    fi
    
    log_info "PostgreSQL is installed"
    
    # Check if PostgreSQL service is running
    if systemctl is-active --quiet postgresql 2>/dev/null; then
        log_info "PostgreSQL service is running"
    elif systemctl is-active --quiet postgresql-* 2>/dev/null; then
        log_info "PostgreSQL service is running"
    elif brew services list 2>/dev/null | grep -q "postgresql.*started"; then
        log_info "PostgreSQL service is running (Homebrew)"
    else
        log_warn "PostgreSQL service may not be running"
        log_info "Try starting it with:"
        log_info "  sudo systemctl start postgresql  (Linux)"
        log_info "  brew services start postgresql  (macOS)"
        
        read -p "Continue anyway? (y/n): " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            exit 1
        fi
    fi
}

# Check if requirements.txt exists
check_requirements() {
    log_step "Checking requirements file..."
    
    if [ ! -f "$REQUIREMENTS_FILE" ]; then
        log_error "requirements.txt not found in current directory"
        exit 1
    fi
    
    log_info "Found $REQUIREMENTS_FILE"
}

# Check if necessary source files exist
check_source_files() {
    log_step "Checking source files..."
    
    if [ ! -f "src/pre_processing.py" ]; then
        log_error "src/pre_processing.py not found"
        exit 1
    fi
    
    if [ ! -f "src/main_gradio_interface.py" ]; then
        log_error "src/main_gradio_interface.py not found"
        exit 1
    fi
    
    log_info "All source files found"
}

# Setup virtual environment
setup_venv() {
    log_step "Setting up virtual environment..."
    
    if [ -d "$VENV_DIR" ]; then
        log_warn "Virtual environment already exists"
        read -p "Remove and recreate? (y/n): " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            log_info "Removing existing virtual environment..."
            rm -rf "$VENV_DIR"
        else
            log_info "Using existing virtual environment"
            source "$VENV_DIR/bin/activate"
            return 0
        fi
    fi
    
    log_info "Creating virtual environment..."
    python3 -m venv "$VENV_DIR" || {
        log_error "Failed to create virtual environment"
        exit 1
    }
    
    log_info "Activating virtual environment..."
    source "$VENV_DIR/bin/activate" || {
        log_error "Failed to activate virtual environment"
        exit 1
    }
    
    log_info "Virtual environment activated"
}

# Install dependencies
install_dependencies() {
    log_step "Installing dependencies..."
    
    # Upgrade pip first
    log_info "Upgrading pip..."
    pip install --upgrade pip --quiet || {
        log_error "Failed to upgrade pip"
        exit 1
    }
    
    log_info "Installing requirements from $REQUIREMENTS_FILE..."
    pip install -r "$REQUIREMENTS_FILE" || {
        log_error "Failed to install requirements"
        exit 1
    }
    
    log_info "Dependencies installed successfully"
}

# Create database if it doesn't exist
setup_database() {
    log_step "Setting up database..."
    
    # Check if database already exists
    if psql -lqt | cut -d \| -f 1 | grep -qw "$DB_NAME"; then
        log_warn "Database '$DB_NAME' already exists"
        read -p "Drop and recreate? (y/n): " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            log_info "Dropping existing database..."
            dropdb "$DB_NAME" || {
                log_error "Failed to drop database"
                exit 1
            }
            log_info "Creating database '$DB_NAME'..."
            createdb "$DB_NAME" || {
                log_error "Failed to create database"
                exit 1
            }
        else
            log_info "Using existing database"
            return 0
        fi
    else
        log_info "Creating database '$DB_NAME'..."
        createdb "$DB_NAME" || {
            log_error "Failed to create database"
            log_info "Make sure PostgreSQL is running and you have permissions"
            exit 1
        }
    fi
    
    log_info "Database '$DB_NAME' ready"
}

run_preprocessing() {
    log_step "Running preprocessing..."
    
    python3 src/pre_processing.py || {
        log_error "Preprocessing failed"
        exit 1
    }
    
    log_info "Preprocessing completed successfully"
}

main() {
    echo "========================================="
    echo " SWCCG Rules Guru Setup"
    echo "========================================="
    echo ""
    
    # Pre-flight checks
    check_python
    check_postgresql
    check_requirements
    check_source_files
    
    # Setup
    setup_venv
    install_dependencies
    setup_database
    
    # Process data
    run_preprocessing
    
    # Cleanup happens automatically via trap
}

# Run main function
main