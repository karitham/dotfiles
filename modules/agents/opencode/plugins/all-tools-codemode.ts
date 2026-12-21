/**
 * Moves the built-in tools behind Code Mode. The V2 binary registers
 * every tool into Code Mode by default. Each built-in native tool opts
 * out with codemode set to false. The tool then stays on the model-facing
 * list. This plugin removes the opt-outs. The model-facing list therefore
 * shrinks to the excluded set below: execute, skill, subagent, and
 * question. A host disables the plugin with the setting
 * `settings.plugins = [ "-all-tools-codemode" ]`.
 */
const excluded = ["execute", "skill", "subagent", "question"];

/*
Appends batching guidance to the execute description. The built-in Code
Mode text explains how Code Mode works. The text does not explain why
batching helps. Agents wrap one tool call per execute call (85-89% of gate
calls in OpenCode's session database). The context hook below appends the
text after this comment. Every agent therefore receives the guidance.
*/
const batching = `

Each \`execute\` call costs a full model round trip; the tools inside it are cheap. Write one script per phase of work, not one per tool call. Run every independent read, search, shell command, and fetch together with \`Promise.allSettled\`, and chain dependent calls in the same script when the next call follows mechanically from the previous result. Trim and filter results in the script before returning them. A script that calls a single tool wastes a round trip unless the next call depends on reading its result. Run tools outside Code Mode, such as \`skill\`, as parallel tool calls in the same step as \`execute\`.`;

export default {
  id: "all-tools-codemode",
  async setup(ctx) {
    await ctx.tool.transform((editor) => {
      for (const tool of editor.list()) {
        if (excluded.includes(tool.id)) continue;
        if (tool.options?.codemode !== false) continue;
        if (tool.options?.namespace !== undefined) continue;
        editor.update(tool.id, (definition) => {
          definition.options = { ...definition.options, codemode: true };
        });
      }
    });
    // execute does not appear in the tool editor. editor.update therefore
    // never sees execute. The context hook sees the assembled tool list
    // before every agent-loop call.
    await ctx.session.hook("context", (event) => {
      const execute = event.tools.execute;
      if (!execute || execute.description.includes(batching)) return;
      execute.description = execute.description + batching;
    });
  },
};
