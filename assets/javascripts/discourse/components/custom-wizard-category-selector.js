import { computed } from "@ember/object";
import { makeArray } from "discourse/lib/helpers";
import PermissionType from "discourse/models/permission-type";
import CategorySelector from "discourse/select-kit/components/category-selector";

export default CategorySelector.extend({
  classNames: ["category-selector", "wizard-category-selector"],
  content: computed(
    "categoryIds.[]",
    "blacklist.[]",
    "whitelist.[]",
    "topicCreateAllowed",
    function () {
      const whitelist = makeArray(this.whitelist);

      return this._super().filter((category) => {
        if (whitelist.length && whitelist.indexOf(category.id) === -1) {
          return false;
        }
        return !this.topicCreateAllowed || this.canCreateTopicIn(category);
      });
    }
  ),

  // Mirrors Category.topic_create_allowed on the server.
  canCreateTopicIn(category) {
    if (
      category.isUncategorizedCategory &&
      !this.siteSettings.allow_uncategorized_topics &&
      !this.currentUser?.staff
    ) {
      return false;
    }
    return category.permission === PermissionType.FULL;
  },
});
