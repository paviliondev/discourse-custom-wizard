import { action } from "@ember/object";
import TextareaEditor from "discourse/components/composer/textarea-editor";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import getUrl from "discourse/lib/get-url";
import loadRichEditor from "discourse/lib/load-rich-editor";
import { withPluginApi } from "discourse/lib/plugin-api";
import DiscourseURL from "discourse/lib/url";
import CustomWizardTextareaEditor from "../components/custom-wizard-textarea-editor";

export default {
  name: "custom-wizard-edits",
  initialize(container) {
    const siteSettings = container.lookup("service:site-settings");

    if (!siteSettings.custom_wizard_enabled) {
      return;
    }

    const existing = DiscourseURL.routeTo;
    DiscourseURL.routeTo = function (path, opts) {
      if (path && path.indexOf("/w/") > -1) {
        return (window.location = path);
      }
      return existing.apply(this, [path, opts]);
    };

    withPluginApi((api) => {
      api.modifyClass(
        "component:d-navigation",
        (Superclass) =>
          class extends Superclass {
            @action
            clickCreateTopicButton() {
              // Args on the Glimmer component, properties on the classic one.
              const category = this.args?.category ?? this.category;
              const createTopicWizard =
                category?.custom_fields?.create_topic_wizard;
              if (createTopicWizard) {
                window.location.href = getUrl(`/w/${createTopicWizard}`);
              } else {
                super.clickCreateTopicButton();
              }
            }
          }
      );

      // Core treats any editor other than its own TextareaEditor as the rich
      // editor, so the wizard textarea made the MD/rich toggle start in the
      // wrong state and need two clicks to reach the rich editor.
      api.modifyClass(
        "component:d-editor",
        (Superclass) =>
          class extends Superclass {
            get isRichEditorEnabled() {
              if (this.editorComponent === CustomWizardTextareaEditor) {
                return false;
              }
              return super.isRichEditorEnabled;
            }

            @action
            async toggleRichEditor() {
              await super.toggleRichEditor(...arguments);

              if (
                this.wizardComposer &&
                this.editorComponent === TextareaEditor
              ) {
                this.editorComponent = CustomWizardTextareaEditor;
              }
            }
          }
      );

      api.modifyClass("component:d-editor", {
        pluginId: "custom-wizard",

        // Same choice as core (the user's composition_mode preference, whose
        // default is the default_composition_mode site setting), but with the
        // wizard textarea in place of core's TextareaEditor.
        async setupEditorMode() {
          if (this.wizardComposer) {
            if (this.currentUser?.useRichEditor) {
              this.editorComponent = await loadRichEditor();
            } else {
              this.editorComponent = CustomWizardTextareaEditor;
            }
            return;
          }
          return this._super(...arguments);
        },

        didInsertElement() {
          this._super(...arguments);

          if (this.wizardComposer) {
            this.appEvents.on(
              `wizard-editor:insert-text`,
              this,
              "_wizardInsertText"
            );
            this.appEvents.on(
              "wizard-editor:replace-text",
              this,
              "_wizardReplaceText"
            );
          }
        },

        _wizardInsertText(text, options) {
          if (
            this.session.wizardEventFieldId === this.fieldId &&
            this.element
          ) {
            this.textManipulation.insertText(text, options);
          }
        },

        _wizardReplaceText(oldVal, newVal, opts = {}) {
          if (this.session.wizardEventFieldId === this.fieldId) {
            this.textManipulation.replaceText(oldVal, newVal, opts);
          }
        },
      });

      api.modifyClass("component:category-chooser", {
        pluginId: "custom-wizard",

        categoriesByScope(options = {}) {
          let categories = this._super(options);
          const currentUser = this.currentUser;
          if (!currentUser?.staff) {
            categories = categories.filter((category) => {
              return !category.custom_fields?.create_topic_wizard;
            });
          }
          return categories;
        },
      });

      api.addAdminSidebarSectionLink("plugins", {
        name: "admin_wizards",
        label: "admin.wizard.nav_label",
        route: "adminWizardsWizard",
        icon: "hat-wizard",
      });

      if (api.getCurrentUser()?.admin) {
        api.addModelMethod(
          "admin-user",
          "clearWizardRedirect",
          function (user) {
            return ajax(`/admin/users/${user.id}/wizards/clear_redirect`, {
              type: "PUT",
            })
              .then(() => {
                user.setProperties({
                  redirect_to_wizard: null,
                });
              })
              .catch(popupAjaxError);
          }
        );
      }
    });
  },
};
