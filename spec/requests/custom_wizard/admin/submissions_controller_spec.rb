# frozen_string_literal: true

describe CustomWizard::AdminSubmissionsController do
  fab!(:admin_user) { Fabricate(:user, admin: true) }
  fab!(:user1, :user)
  fab!(:user2, :user)
  let(:template) { get_wizard_fixture("wizard") }
  let(:wizard_id) { template["id"] }

  def submit(user, value)
    CustomWizard::Submission.new(
      CustomWizard::Wizard.create(wizard_id, user),
      step_1_field_1: value,
      submitted_at: Time.now.iso8601,
    ).save
  end

  before do
    CustomWizard::Template.save(template, skip_jobs: true)
    submit(user1, "First answer")
    submit(user2, "Second answer")
    sign_in(admin_user)
  end

  describe "#show" do
    it "returns the wizard's submissions with their users" do
      get "/admin/wizards/submissions/#{wizard_id}.json"

      expect(response.status).to eq(200)
      expect(response.parsed_body["wizard"]["id"]).to eq(wizard_id)
      expect(response.parsed_body["total"]).to eq(2)
      expect(
        response.parsed_body["submissions"].map do |submission|
          [submission["user"]["username"], submission["fields"]["step_1_field_1"]["value"]]
        end,
      ).to contain_exactly([user1.username, "First answer"], [user2.username, "Second answer"])
    end

    it "returns a page of submissions and the total" do
      (CustomWizard::Submission::PAGE_LIMIT - 1).times do |index|
        submit(Fabricate(:user), "Answer #{index}")
      end

      get "/admin/wizards/submissions/#{wizard_id}.json", params: { page: 1 }

      expect(response.status).to eq(200)
      expect(response.parsed_body["submissions"].size).to eq(1)
      expect(response.parsed_body["total"]).to eq(CustomWizard::Submission::PAGE_LIMIT + 1)
    end

    it "does not query each submission's user separately" do
      get "/admin/wizards/submissions/#{wizard_id}.json"
      baseline = track_sql_queries { get "/admin/wizards/submissions/#{wizard_id}.json" }.size

      3.times { |index| submit(Fabricate(:user), "More #{index}") }

      expect(track_sql_queries { get "/admin/wizards/submissions/#{wizard_id}.json" }.size).to eq(
        baseline,
      )
    end
  end
end
