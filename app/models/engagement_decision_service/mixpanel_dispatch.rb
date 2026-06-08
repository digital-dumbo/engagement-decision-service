module EngagementDecisionService
  class MixpanelDispatch < (defined?(ApplicationRecord) ? ApplicationRecord : Object)
    if defined?(ApplicationRecord)
      self.table_name = "mixpanel_dispatches"

      scope :pending, -> { where(dispatch_status: "pending").order(created_at: :asc) }
    end
  end
end
