# frozen_string_literal: true
module CustomWizardUsersController
  def account_created
    if wizard_id = current_user&.redirect_to_wizard
      return redirect_to "/w/#{wizard_id.dasherize}"
    end
    super
  end
end
