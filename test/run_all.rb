$LOAD_PATH.unshift(File.expand_path("../lib", __dir__))

Dir[File.expand_path("unit/*_test.rb", __dir__)].sort.each { |file| require file }
Dir[File.expand_path("integration/*_test.rb", __dir__)].sort.each { |file| require file }
