# Fictional Financial Planner Reservation System

This is a Rails API application for managing financial planner reservations.

## Requirements

- Ruby 3.4.6
- MySQL 5.6.4 or higher
- Bundler

## Setup

### 1. Clone the repository

```bash
git clone <repository-url>
cd fictional_financial_planner_reservation_system
```

### 2. Install dependencies

```bash
bundle install
```

### 3. Configure environment variables

Set the following environment variables if needed (optional):

```bash
export DATABASE_USERNAME=root
export DATABASE_PASSWORD=
export DATABASE_HOST=127.0.0.1
```

### 4. Database setup

Create the database:

```bash
bin/rails db:create
```

Apply the database schema using Ridgepole:

```bash
bin/rails db:ridgepole:apply
```

Load seed data:

```bash
bin/rails db:seed
```

## Running the application

Start the Rails server:

```bash
bin/rails server
```

The application will be available at `http://localhost:3000`

## Running tests

Execute the test suite using RSpec:

```bash
bundle exec rspec
```

Run specific test files:

```bash
bundle exec rspec spec/models/user_spec.rb
```

Run a specific test:

```bash
bundle exec rspec spec/models/user_spec.rb:10
```

## Deployment

### Render + Aiven MySQL

This application can be deployed on Render with Aiven MySQL database.

#### Required Environment Variables

Set the following environment variables in your Render service:

```bash
DATABASE_URL=<Aiven Service URI with ssl-mode=REQUIRED>
RAILS_ENV=production
RAILS_MASTER_KEY=<your-master-key>
```

#### Notes
- Aiven uses SSL certificates signed by trusted CAs, so no custom CA certificate is needed
- The `ssl-mode=REQUIRED` parameter ensures encrypted connections
- Make sure your Aiven firewall settings allow connections from Render IP addresses if required

## Code quality checks

### Linting

Run RuboCop to check code style:

```bash
bin/rubocop
```

### Security scan

Run Brakeman to scan for security vulnerabilities:

```bash
bin/brakeman
```
