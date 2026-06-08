module EngagementDecisionService
  class StorageError < StandardError
    attr_reader :code, :details

    def initialize(code, message, details = nil)
      super(message)
      @code = code
      @details = details
    end

    def self.postgres(error)
      new(:postgres, "postgres error: #{error}", error)
    end

    def self.redis(error)
      new(:redis, "redis error: #{error}", error)
    end

    def self.serialization(error)
      new(:serialization, "serialization error: #{error}", error)
    end

    def self.not_implemented(message)
      new(:not_implemented, "storage feature not implemented: #{message}", message)
    end
  end
end
