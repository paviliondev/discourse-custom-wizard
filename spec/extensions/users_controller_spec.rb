# frozen_string_literal: true

describe CustomWizardUsersController, type: :request do
  let(:template) { get_wizard_fixture("wizard") }
  fab!(:user)

  before do
    template["after_signup"] = true
    CustomWizard::Template.save(template, skip_jobs: true)
  end

  it "redirects a user to wizard after sign up if after signup is enabled" do
    sign_in(user)
    get "/u/account-created"
    expect(response).to redirect_to("/w/super-mega-fun-wizard")
  end

  it "does not redirect a user who has completed the wizard" do
    template["steps"].each do |step|
      CustomWizard::UserHistory.create!(
        action: CustomWizard::UserHistory.actions[:step],
        actor_id: user.id,
        context: template["id"],
        subject: step["id"],
      )
    end

    sign_in(user)
    get "/u/account-created"
    expect(response).to redirect_to("/")
  end
end
