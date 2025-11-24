namespace :db do
  namespace :ridgepole do
    desc "Apply database schema changes (use --dry-run for preview)"
    task apply: :environment do
      dry_run = ENV["DRY_RUN"] == "true" || ARGV.include?("--dry-run")

      config_file = Rails.root.join("config/database.yml")
      schema_file = Rails.root.join("db/Schemafile")
      env = Rails.env

      cmd = "bundle exec ridgepole -c #{config_file} -E #{env} -f #{schema_file} --apply"
      cmd += " --dry-run" if dry_run

      puts dry_run ? "Previewing schema changes..." : "Applying schema changes..."

      system(cmd) || abort("Ridgepole command failed")

      puts "\nSchema operation completed successfully!" unless dry_run
    end
  end
end
