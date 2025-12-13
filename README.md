# Fictional Financial Planner Reservation System
 
This is a Rails API application for managing financial planner reservations as fictional.

## Backend

### Setup

#### 1. Clone the repository

```bash
git clone <repository-url>
cd fictional_financial_planner_reservation_system
```

#### 2. awake the devcontainer

Open the project in VSCode and use the Remote - Containers extension to open it in a devcontainer.

#### 3. Install dependencies

```bash
bundle install
```

#### 4. Database setup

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

### Running tests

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

### Deployment

#### Render + Aiven MySQL

This application can be deployed on Render with Aiven MySQL database.

#### Linting

Run RuboCop to check code style:

```bash
bin/rubocop
```

#### Type checking

Run type check with RBS and Steep:

```bash
bin/typecheck
```

#### Security scan

Run Brakeman to scan for security vulnerabilities:

```bash
bin/brakeman
```

### Type System (RBS + Steep)

This project uses RBS for type signatures and Steep for static type checking.

#### Type Definition Files

Type definitions are stored in the `sig/` directory:

- `sig/application_record.rbs` - Base model type definitions
- `sig/application_controller.rbs` - Base controller type definitions
- `sig/models/` - Model type definitions

## Frontend
T.B.D.
