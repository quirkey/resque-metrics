dir = File.dirname(File.expand_path(__FILE__))
require 'rubygems'
require 'bundler'
require 'fileutils'
begin
  Bundler.setup(:default, :development)
rescue Bundler::BundlerError => e
  $stderr.puts e.message
  $stderr.puts "Run `bundle install` to install missing gems"
  exit e.status_code
end

$LOAD_PATH.unshift(File.join(File.dirname(__FILE__), '..', 'lib'))
$LOAD_PATH.unshift(File.dirname(__FILE__))
$TESTING = true

# Run jobs in-process so hook callbacks are visible to the test.
ENV['FORK_PER_JOB'] = 'false'

require 'resque/metrics'

#
# make sure we can run redis
#

if ENV['BOXEN_REDIS_PORT']
  redis_port = ENV['BOXEN_REDIS_PORT']
else
  if !system("which redis-server")
    puts '', "** can't find `redis-server` in your path"
    puts "** try running `sudo rake install`"
    abort ''
  end

  #
  # start our own redis when the tests start,
  # kill it when they end
  #

  pidfile = File.join(dir, "redis-test.pid")
  at_exit do
    next unless File.exist?(pidfile)

    pid = File.read(pidfile).to_i
    if pid > 0
      puts "Killing test redis server..."
      Process.kill("KILL", pid) rescue nil
    end
    FileUtils.rm_f(pidfile)
    FileUtils.rm_rf("#{dir}/dump.rdb")
  end

  puts "Starting redis for testing at localhost:9736..."
  system("redis-server", "#{dir}/redis-test.conf") || abort("Failed to start redis-server")

  redis_port = 9736
end
Resque.redis = "localhost:#{redis_port}:2"

require 'minitest/autorun'

class SomeJob
  extend Resque::Metrics

  @queue = :jobs

  def self.perform(x, y)
    sleep 0.02
  end

end

class FailureJob
  extend Resque::Metrics

  @queue = :jobs

  def self.perform
    raise "failing lol"
  end
end
