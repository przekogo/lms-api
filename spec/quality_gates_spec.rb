require "open3"
require "tmpdir"

RSpec.describe "Local quality gates" do
  def run_check(command)
    Dir.mktmpdir do |directory|
      scripts = File.join(directory, "bin")
      Dir.mkdir(scripts)
      %w[check lint security test].each { |name| File.symlink(File.expand_path("bin/#{name}"), "#{scripts}/#{name}") }
      stub = File.expand_path("fixtures/command", __dir__)
      %w[docker bundle rails smoke].each { |name| File.symlink(stub, "#{scripts}/#{name}") }
      env = { "PATH" => "#{scripts}:#{ENV.fetch('PATH')}", "FAIL_COMMAND" => command }
      Open3.capture2e(env, "bin/check", chdir: directory).last.exitstatus
    end
  end

  %w[rubocop brakeman bundle-audit db:prepare rspec smoke].each do |command|
    it "propagates failure from #{command}" do
      expect(run_check(command)).to eq(42)
    end
  end
end
