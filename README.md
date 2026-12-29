# Celebrían

A Koha plugin for changing how the OPAC looks, without writing any CSS.

Pick a layout, set your colors, fonts and logo, and choose what shows on the search results and detail pages. Each library can have its own theme.

## Requirements

- Koha 25.05 or newer
- Plugins turned on in `koha-conf.xml` (`<enable_plugins>1</enable_plugins>`)

## Installing

1. Download the `.kpz` file from [Releases](https://github.com/ricofreak/koha-plugin-opac-theme-celebrian/releases).
2. In the staff interface, go to **Administration > Manage plugins** and upload it.
3. Restart Koha.
4. Open **Actions > Configure**, check **Enable Celebrían on the OPAC**, and save.

Nothing changes on the OPAC until that box is checked.

If the OPAC already has custom CSS in `OPACUserCSS`, try clearing it on a test server first. Old rules can override the theme.

## Themes

A theme is a saved set of choices: a layout, colors, fonts and so on.

- **Default theme:** always there. It's used when nothing else applies.
- **Active theme:** used for everyone whose library doesn't have its own theme. Good for something temporary, like a holiday theme.
- **Library themes:** pick one or more libraries on the theme form. A library can only have one theme.

For each person, the OPAC looks for a theme in this order:

1. their library's theme
2. the active theme
3. the default theme

Their library is the one they're logged in to. If they aren't logged in, it comes from `OPAC_BRANCH_DEFAULT` in the Apache config for that OPAC:

```apache
SetEnv OPAC_BRANCH_DEFAULT "CPL"
RequestHeader add X-Koha-SetEnv "OPAC_BRANCH_DEFAULT CPL"
```

The second line is needed when Koha runs under Plack.

## What you can change

- **Appearance:** layout, main colors, and separate colors for the header, search bar, More searches, login box, breadcrumbs and footer. The form shows whether text is easy enough to read (WCAG AA and AAA).
- **Logo and fonts:** library name, logo, fonts and text size
- **Page layout:** full width, breadcrumbs and the size of More searches
- **Search:** search box text, cover images, search filters, and what each result shows
- **Detail page:** what shows on a record

## Layouts

A layout changes the shape of the OPAC, such as tabs, bands and buttons. It doesn't set any colors, so set those in the theme.

| Layout | What it looks like |
|---|---|
| ByWater Model | Capital letters, outlined buttons and a color gradient behind the page |
| City College | Full-width bands and square corners |
| Community College | Rounded title bars and tabs |
| Memorial Library | Capital letters, solid buttons and a circle in the corner of the page |
| Park City | Solid header band and large dark buttons |

Some layouts load their fonts from Google Fonts. If you use Koha's Content-Security-Policy, allow `fonts.googleapis.com` in `style-src` and `fonts.gstatic.com` in `font-src`.

### Adding a layout

Add a CSS file to `Koha/Plugin/Com/ByWaterSolutions/Celebrian/themes/` and restart Koha. It shows up in the Layout list by itself.

- The file name can only have lowercase letters, numbers, `_` and `-`.
- Start the file with its name:

```css
/*
Name: My Layout
Description: What it looks like or where it came from
*/
```

- Don't hard-code colors. Use the CSS variables, like `var(--cel-primary)`. They all start with `--cel-` and are listed at the top of `css/celebrian.css` and in `@SETTINGS` in `Celebrian.pm`.
- Don't use `!important`. The theme's settings load after the layout and need to be able to override it.

## Development

In [koha-testing-docker](https://gitlab.com/koha-community/koha-testing-docker), install the plugin once:

```bash
perl /kohadevbox/koha/misc/devel/install_plugins.pl
```

After changing a file, run `restart_all`.

To build a `.kpz`:

```bash
zip -r koha-plugin-opac-theme-celebrian.kpz Koha
```

## License

Celebrían is free software under the [GNU General Public License](LICENSE), version 3 or later.

It includes [colord](https://github.com/omgovich/colord), which is under the [MIT license](Koha/Plugin/Com/ByWaterSolutions/Celebrian/js/colord/LICENSE.md).
