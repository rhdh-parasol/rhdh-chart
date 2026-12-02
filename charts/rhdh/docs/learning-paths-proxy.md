# Learning Paths and homepage proxy configuration

This is a mitigation for configurations that use the same proxy endpoint for
Learning Paths and the homepage Quick Access card. It does not change the chart.
The `appConfig` value is a map, and its keys can be reordered when Helm renders
it into the ConfigMap. Overlapping `pathRewrite` patterns therefore must not
rely on their order: the proxy uses the first matching rule.

Both clients use `developerHub.proxyPath`: the homepage requests that path and
Learning Paths appends `/learning-paths`. The example below uses one endpoint
with non-overlapping rules, so either rule order works. Replace the synthetic
host and paths with your own HTTPS server and JSON files. The homepage file must
contain Quick Access data; the Learning Paths file must use the format described
in the [app-defaults documentation](https://github.com/redhat-developer/rhdh-plugins/blob/main/workspaces/app-defaults/plugins/app-defaults/README.md#customizing-learning-paths).
The patterns assume the default Backstage proxy prefix `/api/proxy`.

```yaml
appConfig:
  developerHub:
    proxyPath: /developer-hub
  proxy:
    endpoints:
      /developer-hub:
        target: https://content.example.test
        changeOrigin: true
        secure: true
        pathRewrite:
          '^/api/proxy/developer-hub/learning-paths(?=\?|$)': /content/learning-paths.json
          '^/api/proxy/developer-hub(?=\?|$)': /content/homepage.json
```

The lookahead limits each match to its own path while retaining any query
string. If you change the proxy prefix or path, update both patterns. This
example does not cover other paths on the endpoint; configure those separately
with non-overlapping patterns. Verify the JSON sources and access policies in
your own environment.
