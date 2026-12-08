# Releasing Healo Frameos

A release is made by pushing a version tag. GitHub then builds the zip, attaches it to a GitHub release and uploads it to CurseForge.

## One-time setup

1. Create the project at https://authors.curseforge.com (game: World of Warcraft, class: Addons) and wait for approval.
2. Copy the numeric project ID from the project page and add this line to `HealoFrameos.toc`, under `## Version`:

   `## X-Curse-Project-ID: 123456`

   Without this line the zip is still built and attached to the GitHub release, but nothing is sent to CurseForge.
3. Create an API token at https://authors.curseforge.com/account/api-tokens.
4. Store it in the GitHub repository as a secret named `CF_API_KEY`:

   `gh secret set CF_API_KEY`

## Making a release

1. Commit the changes and push them.
2. Tag the commit and push the tag:

   ```
   git tag v0.3.0
   git push origin v0.3.0
   ```

3. Watch the run under the repository's Actions tab.

## Release type

The tag name decides how CurseForge labels the file:

| Tag | Label |
| --- | --- |
| `v0.3.0` | Release |
| `v0.3.0-beta1` | Beta |
| `v0.3.0-alpha1` | Alpha |

## Version number

`HealoFrameos.toc` holds `## Version: @project-version@`. The packager replaces it with the tag name in the released zip. In the development copy the game shows the placeholder text, which is expected.

## Changelog

The changelog on CurseForge is built from the commit messages since the previous tag, so keep them short and readable.
