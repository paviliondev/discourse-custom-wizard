import Component from "@glimmer/component";
import { action } from "@ember/object";
import { optionalRequire } from "discourse/lib/utilities";

export default class WizardValueList extends Component {
  // Admin-only, so it's looked up once the admin bundle has loaded
  get valueList() {
    return optionalRequire("discourse/admin/components/value-list");
  }

  @action
  onChange(values) {
    this.args.onChange(values.join("\n"));
  }

  <template>
    {{#if this.valueList}}
      <this.valueList
        @addKey={{@addKey}}
        @onChange={{this.onChange}}
        @values={{@values}}
      />
    {{/if}}
  </template>
}
