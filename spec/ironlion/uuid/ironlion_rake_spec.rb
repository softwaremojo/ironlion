# frozen_string_literal: true

require "rake"

RSpec.describe "ironlion:install rake task" do
  let(:rake) { Rake::Application.new }
  let(:task_path) { File.expand_path("../../../lib/ironlion/uuid/tasks/ironlion.rake", __dir__) }

  before do
    Rake.application = rake
    rake.define_task(Rake::Task, :environment)
    load task_path

    rails_app = Struct.new(:eager_loaded) do
      def eager_load! = self.eager_loaded = true
    end.new(false)
    stub_const("Rails", Module.new)
    allow(Rails).to receive(:application).and_return(rails_app)

    pool = Object.new
    conn = connection
    pool.define_singleton_method(:with_connection) { |&block| block.call(conn) }

    ar_base = Class.new
    ar_base.define_singleton_method(:connection_pool) { pool }
    stub_const("ActiveRecord::Base", ar_base)

    IronLion::UUID.configure { tenant bits: 4 }
  end

  after do
    Rake.application = nil
  end

  it "reports skipped (PostgreSQL only) on non-PostgreSQL adapters" do
    sqlite = Data.define(:adapter_name).new("SQLite")
    allow(ActiveRecord::Base.connection_pool).to receive(:with_connection).and_yield(sqlite)

    expect { rake["ironlion:install"].invoke }
      .to output("IronLion: skipped (PostgreSQL only)\n").to_stdout
  end

  it "reports installed with no tables on PostgreSQL when empty" do
    installer = instance_double(
      IronLion::UUID::Installer,
      call: IronLion::UUID::Installer::Report.new(installed: [], skipped: [])
    )
    allow(IronLion::UUID::Installer).to receive(:new).and_return(installer)

    expect { rake["ironlion:install"].invoke }
      .to output("IronLion: installed; no tables use IronLion ids yet\n").to_stdout
  end

  it "prints the report on PostgreSQL when tables are installed or skipped" do
    report = IronLion::UUID::Installer::Report.new(
      installed: [%w[orders Order]],
      skipped: [["payments", "its id defaults to gen_random_uuid()"]]
    )
    installer = instance_double(IronLion::UUID::Installer, call: report)
    allow(IronLion::UUID::Installer).to receive(:new).and_return(installer)

    expect { rake["ironlion:install"].invoke }
      .to output("IronLion:\n#{report}\n").to_stdout
  end

  def connection
    Data.define(:adapter_name).new("PostgreSQL")
  end
end
