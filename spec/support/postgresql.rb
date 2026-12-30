# frozen_string_literal: true

# Runs examples tagged :postgresql against a real database, each inside a
# transaction (with its own schema) that is rolled back afterwards.
# Set IRONLION_TEST_DATABASE_URL to point elsewhere; without a reachable
# database the examples are skipped. Set IRONLION_REQUIRE_DATABASE to a truthy
# value (e.g. 1, as CI does) to make them fail instead, so a broken database can't pass silently.
module PostgreSQLHelpers
  DATABASE = ENV.fetch("IRONLION_TEST_DATABASE_URL", "postgres:///ironlion_test")
  FALSY_VALUES = %w[0 false no].freeze

  def self.env_flag?(value)
    normalized = value.to_s.strip.downcase
    !normalized.empty? && !FALSY_VALUES.include?(normalized)
  end

  # Read once at load time: spec_helper clears IRONLION_* around each example.
  REQUIRE_DATABASE = env_flag?(ENV.fetch("IRONLION_REQUIRE_DATABASE", nil))

  BEGIN_SQL = "BEGIN; CREATE SCHEMA ironlion_spec; SET LOCAL search_path = ironlion_spec, public"

  def self.connection
    return @connection if defined?(@connection) && (@connection.nil? || @connection_pid == Process.pid)

    @connection_pid = Process.pid
    @connection =
      begin
        require "pg"
        PG.connect(DATABASE).tap { |connection| connection.set_notice_processor { nil } }
      rescue LoadError, PG::Error => e
        @error = e
        nil
      end
  end

  def self.begin_spec_transaction
    connection.exec(BEGIN_SQL)
  rescue PG::ConnectionBad
    # A forked child exiting normally can terminate the inherited socket;
    # reset once before failing on a real database outage.
    connection.reset
    connection.set_notice_processor { nil }
    connection.exec(BEGIN_SQL)
  end

  def self.error = @error

  # The reason to skip an example that needs the database, or a raise when
  # IRONLION_REQUIRE_DATABASE is truthy.
  def self.unavailable(error)
    reason = "no PostgreSQL at #{DATABASE}"
    return reason unless REQUIRE_DATABASE

    raise "IRONLION_REQUIRE_DATABASE is set, but there is #{reason} " \
          "(IRONLION_TEST_DATABASE_URL). #{error.class}: #{error.message.strip}"
  end

  def db = PostgreSQLHelpers.connection

  def sql(statement, *params)
    result = params.empty? ? db.exec(statement) : db.exec_params(statement, params)
    result.values
  end

  def value(statement, *params) = sql(statement, *params).dig(0, 0)

  def install(format)
    db.exec(IronLion::UUID::PostgreSQL.new(format).install_sql)
  end
end

RSpec.configure do |config|
  config.include PostgreSQLHelpers, :postgresql

  config.around(:each, :postgresql) do |example|
    if PostgreSQLHelpers.connection.nil?
      skip PostgreSQLHelpers.unavailable(PostgreSQLHelpers.error)
    else
      PostgreSQLHelpers.begin_spec_transaction
      begin
        example.run
      ensure
        db.exec("ROLLBACK")
      end
    end
  end
end
