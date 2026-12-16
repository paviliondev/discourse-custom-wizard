# frozen_string_literal: true
class CustomWizard::Submission
  include ActiveModel::SerializerSupport

  PAGE_LIMIT = 50
  KEY = "submissions"
  META = %w[updated_at submitted_at route_to redirect_on_complete redirect_to]

  attr_reader :id, :wizard

  attr_accessor :fields, :permitted_param_keys

  META.each { |attr| class_eval { attr_accessor attr } }

  def initialize(wizard, data = {})
    @wizard = wizard

    data = (data || {}).with_indifferent_access
    @id = data["id"] || SecureRandom.hex(12)
    non_field_keys = META + ["id"]
    @fields = data.except(*non_field_keys) || {}

    META.each { |attr| send("#{attr}=", data[attr]) if data[attr] }

    @permitted_param_keys = data["permitted_param_keys"] || []
  end

  def save
    return nil unless wizard.save_submissions
    validate

    submission_list = self.class.list(wizard)
    submissions = submission_list.submissions.select { |submission| submission.id != self.id }
    self.updated_at = Time.now.iso8601
    submissions.push(self)

    submission_data = submissions.map { |submission| data_to_save(submission) }
    PluginStore.set("#{wizard.id}_#{KEY}", wizard.actor_id, submission_data)
  end

  def validate
    self.fields = fields.select { |key, value| validate_field_key(key) }
  end

  def validate_field_key(key)
    wizard.field_ids.include?(key) || wizard.action_ids.include?(key) ||
      permitted_param_keys.include?(key)
  end

  def fields_and_meta
    result = fields

    META.each do |attr|
      if value = self.send(attr)
        result[attr] = value
      end
    end

    result
  end

  def present?
    fields_and_meta.present?
  end

  def data_to_save(submission)
    data = { id: submission.id }

    data.merge!(submission.fields_and_meta)

    if submission.permitted_param_keys.present?
      data[:permitted_param_keys] = submission.permitted_param_keys
    end

    data
  end

  def submitted?
    !!submitted_at
  end

  def self.get(wizard)
    data = PluginStore.get("#{wizard.id}_#{KEY}", wizard.actor_id).last
    new(wizard, data)
  end

  def remove
    if present?
      data = PluginStore.get("#{@wizard.id}_#{KEY}", wizard.actor_id)
      data.delete_if { |sub| sub["id"] == @id }
      PluginStore.set("#{@wizard.id}_#{KEY}", wizard.actor_id, data)
    end
  end

  # Copies the answers of a submitted wizard into a new draft, so the wizard opens prefilled
  # and the user can correct and resubmit it. Returns the draft, or nil if the wizard can't be
  # reopened for the user, or if the user already has a draft with answers, which is never
  # overwritten.
  def self.reopen(user, wizard_id, submission_id)
    wizard = CustomWizard::Wizard.create(wizard_id, user)
    return if !wizard&.save_submissions || !wizard.can_access?

    submissions = list(wizard).submissions
    drafts = submissions.reject(&:submitted?)
    return if drafts.any? { |draft| draft.fields.present? }

    original = submissions.find { |submission| submission.id == submission_id }
    return if original.blank?

    drafts.each(&:remove)

    draft = new(wizard, original.fields.slice(*wizard.field_ids))
    draft.save
    draft
  end

  def self.cleanup_incomplete_submissions(wizard)
    all_submissions = list(wizard)
    sorted_submissions =
      all_submissions
        .submissions
        .sort_by do |submission|
          zero_epoch_time = DateTime.strptime("0", "%s")
          [
            submission.submitted_at ? Time.iso8601(submission.submitted_at) : zero_epoch_time,
            submission.updated_at ? Time.iso8601(submission.updated_at) : zero_epoch_time,
          ]
        end
        .reverse

    has_incomplete = false
    valid_submissions =
      sorted_submissions.select do |submission|
        to_be_included = submission.submitted_at || !has_incomplete
        has_incomplete = true if !submission.submitted_at

        to_be_included
      end

    valid_data = valid_submissions.map { |submission| submission.data_to_save(submission) }
    PluginStore.set("#{wizard.id}_#{KEY}", wizard.actor_id, valid_data)
  end

  def self.list(wizard, order_by: nil, page: nil)
    list_actor_id = wizard.actor_id
    list_user = wizard.user if wizard.user.present?

    params = { plugin_name: "#{wizard.id}_#{KEY}" }
    params[:key] = list_actor_id if list_actor_id

    query = PluginStoreRow.where(params)
    query = query.order(order_by) if order_by

    result = OpenStruct.new(submissions: [], total: nil)
    actor_keys = {}.compare_by_identity

    query
      .pluck(:key, :value)
      .each do |key, value|
        submission_data = ::JSON.parse(value)
        next if !submission_data.any?

        submission_data.each do |data|
          submission = new(wizard.clone, data)
          actor_keys[submission] = key
          result.submissions.push(submission)
        end
      end

    result.total = result.submissions.size
    result.submissions.sort_by! { |h| [h.submitted_at ? 1 : 0, h.submitted_at] }.reverse!

    if !page.nil?
      start = page * PAGE_LIMIT
      length = PAGE_LIMIT

      if result.submissions.length > start
        result.submissions = result.submissions[start, length]
      else
        result.submissions = []
      end
    end

    assign_users(result.submissions, actor_keys, list_user)

    result
  end

  def self.assign_users(submissions, actor_keys, list_user)
    users =
      if list_user
        {}
      else
        user_ids = submissions.map { |submission| actor_keys[submission].to_i }.uniq
        User.where(id: user_ids).index_by(&:id)
      end

    submissions.each do |submission|
      user = list_user || users[actor_keys[submission].to_i]
      submission.wizard.user = user if user.present?
    end
  end
  private_class_method :assign_users
end
