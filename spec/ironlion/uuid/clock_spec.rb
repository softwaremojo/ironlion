# frozen_string_literal: true

RSpec.describe IronLion::UUID::Clock do
  let(:now) { [1000] }
  let(:clock) { described_class.new(3, source: -> { now.first }) }

  it "counts up within a millisecond and resets in the next" do
    expect(Array.new(3) { clock.tick }).to eq([[1000, 0], [1000, 1], [1000, 2]])
    now[0] = 1001
    expect(clock.tick).to eq([1001, 0])
  end

  it "borrows the next millisecond rather than blocking when the sequence runs out" do
    ticks = Array.new(6) { clock.tick }
    expect(ticks).to eq(
      [[1000, 0], [1000, 1], [1000, 2], [1000, 3], [1001, 0], [1001, 1]]
    )
  end

  it "stays monotonic when the system clock steps backwards" do
    clock.tick
    now[0] = 900
    expect(clock.tick).to eq([1000, 1])
  end

  it "returns the time alone when the format has no counter" do
    expect(described_class.new(source: -> { 5 }).tick).to eq([5, nil])
  end

  it "accepts negative pre-1970 timestamps on the first tick" do
    expect(described_class.new(3, source: -> { -50_000 }).tick).to eq([-50_000, 0])
    expect(described_class.new(3, source: -> { -1 }).tick).to eq([-1, 0])
  end

  it "keeps negative timestamps monotonic and borrows the next millisecond when exhausted" do
    neg_now = [-50_000]
    neg_clock = described_class.new(2, source: -> { neg_now.first })

    expect(neg_clock.tick).to eq([-50_000, 0])
    neg_now[0] = -60_000
    expect(neg_clock.tick).to eq([-50_000, 1])
    expect(neg_clock.tick).to eq([-50_000, 2])
    expect(neg_clock.tick).to eq([-49_999, 0])
  end

  it "commits counter state only after with_counter_timestamp succeeds" do
    expect(clock.with_counter_timestamp { |ms, seq| [ms, seq] }).to eq([1000, 0])

    expect do
      clock.with_counter_timestamp { raise "encoding failed" }
    end.to raise_error(RuntimeError, "encoding failed")

    expect(clock.tick).to eq([1000, 1])
  end

  it "never repeats under contention" do
    format = IronLion::UUID.define { sequence bits: 4 }
    threads = Array.new(8) do
      Thread.new { Array.new(2000) { format.generate } }
    end
    ids = threads.flat_map(&:value)

    pairs = ids.map { [it.created_at, it.sequence] }
    expect(pairs.uniq.size).to eq(ids.size)
  end
end
