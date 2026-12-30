# frozen_string_literal: true

RSpec.describe "PostgreSQLHelpers" do
  def fork_backend_pid
    reader, writer = IO.pipe
    pid = fork do
      reader.close
      writer.write(PostgreSQLHelpers.connection.backend_pid)
      writer.close
      exit!(0)
    end
    writer.close
    child_pid = reader.read.to_i
    reader.close
    _, status = Process.wait2(pid)
    [status, child_pid]
  end

  it "opens a separate connection in a forked child without sharing the parent's backend" do
    parent = PostgreSQLHelpers.connection
    skip PostgreSQLHelpers.unavailable(PostgreSQLHelpers.error) if parent.nil?

    status, child_pid = fork_backend_pid

    expect(status).to be_success
    expect(child_pid).not_to eq(parent.backend_pid)
    expect(parent.exec("SELECT 1").values).to eq([["1"]])
  end

  it "resets the connection once if a forked child terminated the inherited socket" do
    connection = PostgreSQLHelpers.connection
    skip PostgreSQLHelpers.unavailable(PostgreSQLHelpers.error) if connection.nil?

    pid = fork { nil }
    _, status = Process.wait2(pid)
    expect(status).to be_success

    PostgreSQLHelpers.begin_spec_transaction
    expect(connection.exec("SELECT 1").values).to eq([["1"]])
  ensure
    connection&.exec("ROLLBACK")
  end
end
