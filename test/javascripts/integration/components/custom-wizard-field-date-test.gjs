import { fillIn, render } from "@ember/test-helpers";
import { module, test } from "qunit";
import { setupRenderingTest } from "discourse/tests/helpers/component-test";
import CustomWizardFieldDate from "discourse/plugins/discourse-custom-wizard/discourse/components/custom-wizard-field-date";

module("Integration | Component | custom-wizard-field-date", function (hooks) {
  setupRenderingTest(hooks);

  test("shows and parses the field format", async function (assert) {
    const field = { format: "DD/MM/YYYY", value: "" };
    const date = moment("2025-03-04");

    await render(
      <template>
        <CustomWizardFieldDate @field={{field}} @date={{date}} />
      </template>
    );
    assert.dom(".date-picker").hasValue("04/03/2025");

    await fillIn(".date-picker", "15/06/2025");
    assert.strictEqual(field.value, "15/06/2025");
  });
});
