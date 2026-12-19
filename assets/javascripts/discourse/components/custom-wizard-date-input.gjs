import { or } from "discourse/truth-helpers";
import DDateInput from "discourse/ui-kit/d-date-input";

const CustomWizardDateInput = <template>
  <DDateInput
    @date={{@date}}
    @format={{or @format "LL"}}
    @onChange={{@onChange}}
    @placeholder={{@format}}
    @relativeDate={{@relativeDate}}
    @tabindex={{@tabindex}}
    @useNativePicker={{false}}
  />
</template>;

export default CustomWizardDateInput;
