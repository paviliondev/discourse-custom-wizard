# frozen_string_literal: true

describe "After signup wizard redirect" do
  let(:template) { get_wizard_fixture("wizard") }

  before do
    template["after_signup"] = true
    CustomWizard::Template.save(template, skip_jobs: true)
    UsersController.any_instance.stubs(:honeypot_or_challenge_fails?).returns(false)
    UsersController.any_instance.stubs(:honeypot_value).returns(nil)
    UsersController.any_instance.stubs(:challenge_value).returns(nil)
  end

  def sign_up
    post "/u.json",
         params: {
           name: "New User",
           username: "newuser",
           password: "strongpassword123",
           email: "newuser@example.com",
         }
    expect(response.status).to eq(200)
    expect(response.parsed_body["success"]).to eq(true)
    User.find_by(username: "newuser")
  end

  def sign_up_with_login_code
    SiteSetting.enable_local_logins_via_code = true
    SiteSetting.must_approve_users = false
    login_code = EmailLoginCode.generate!(email: "codeuser@example.com")

    post "/session/login-code/verify.json",
         params: {
           email: login_code.email,
           login_code: login_code.code,
           username: "codeuser",
         }
    expect(response.status).to eq(200)
    expect(response.parsed_body["account_created"]).to eq(true)
    User.find_by_email("codeuser@example.com")
  end

  it "redirects a newly activated user to the wizard" do
    user = sign_up
    token = Fabricate(:email_token, user: user)

    put "/u/activate-account/#{token.token}.json"
    expect(response.status).to eq(200)
    expect(response.parsed_body["redirect_to"]).to end_with("/w/super-mega-fun-wizard")

    get "/"
    expect(response).to redirect_to("/w/super-mega-fun-wizard")
  end

  it "redirects a user who signs up with an email login code to the wizard" do
    user = sign_up_with_login_code
    expect(user.reload.redirect_to_wizard).to eq("super_mega_fun_wizard")

    get "/"
    expect(response).to redirect_to("/w/super-mega-fun-wizard")
  end

  it "does not set a redirect on first login when after signup is disabled" do
    template["after_signup"] = false
    CustomWizard::Template.save(template, skip_jobs: true)

    expect(sign_up_with_login_code.redirect_to_wizard).to be_nil
  end

  it "does not block the first login if setting the redirect fails" do
    CustomWizard::Wizard.stubs(:after_signup).raises(StandardError, "broken template")
    Discourse.expects(:warn_exception).with(instance_of(StandardError), anything).at_least_once

    expect(sign_up_with_login_code.redirect_to_wizard).to be_nil
  end

  describe "on first login" do
    fab!(:user)

    it "sets the redirect" do
      DiscourseEvent.trigger(:user_first_logged_in, user)
      expect(user.reload.redirect_to_wizard).to eq("super_mega_fun_wizard")
    end

    it "does not set the redirect if the user has completed the wizard" do
      template["steps"].each do |step|
        CustomWizard::UserHistory.create!(
          action: CustomWizard::UserHistory.actions[:step],
          actor_id: user.id,
          context: template["id"],
          subject: step["id"],
        )
      end

      DiscourseEvent.trigger(:user_first_logged_in, user)
      expect(user.reload.redirect_to_wizard).to be_nil
    end

    it "does not set the redirect for an anonymous shadow user" do
      anonymous = Fabricate(:anonymous)
      DiscourseEvent.trigger(:user_first_logged_in, anonymous)
      expect(anonymous.reload.redirect_to_wizard).to be_nil
    end
  end
end
