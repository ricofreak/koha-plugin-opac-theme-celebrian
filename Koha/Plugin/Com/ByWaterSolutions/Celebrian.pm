package Koha::Plugin::Com::ByWaterSolutions::Celebrian;

use Modern::Perl;
use utf8;

use base qw(Koha::Plugins::Base);

use JSON qw(to_json from_json);
use File::Basename qw(dirname);
use C4::Context;
use Koha::Libraries;

our $VERSION = "0.0.1";

our $metadata = {
    name            => 'Celebrían',
    author          => 'Lucas Gass, ByWater Solutions',
    description     => 'Koha OPAC theme and components',
    date_authored   => '2026-10-03',
    date_updated    => '2026-10-03',
    minimum_version => '25.05',
    maximum_version => undef,
    version         => $VERSION,
};

our $SETTINGS_VERSION = 1;    # bump when settings change shape; migrate in upgrade()

# Config page tabs, named and ordered like Galadriel's so its users find
# things where they expect them. A tab only shows once it has settings.
our @TABS = qw( global navbar search moresearch login breadcrumb results online advsearch footer );

# Fixed font stacks, so nothing typed by a user ends up inside a <style> block.
our %FONT_STACKS = (
    system   => q{system-ui, -apple-system, "Segoe UI", Roboto, sans-serif},
    serif    => q{Georgia, "Times New Roman", serif},
    humanist => q{"Gill Sans", "Gill Sans MT", Calibri, sans-serif},
    mono     => q{ui-monospace, "SFMono-Regular", Menlo, monospace},
);
our @FONT_OPTIONS = map { [$_] } qw( theme system serif humanist mono );

our @SETTINGS = (

    # Global tab
    { key => 'theme_enabled',      tab => 'global', group => 'celebrian', type => 'boolean', default => 0, global => 1 },
    { key => 'components_enabled', tab => 'global', group => 'celebrian', type => 'boolean', default => 0, global => 1 },
    { key => 'layout_theme',       tab => 'global', group => 'celebrian', type => 'select',  default => 'none', options => \&_theme_options },

    { key => 'logo_url',    tab => 'global', group => 'logo', type => 'url',    default => '' },
    { key => 'logo_height', tab => 'global', group => 'logo', type => 'number', default => 50,  min => 20, max => 150, unit => 'px', token => '--cel-logo-height' },
    { key => 'logo_width',  tab => 'global', group => 'logo', type => 'number', default => 200, min => 40, max => 500, unit => 'px', token => '--cel-logo-width' },

    { key => 'color_primary',    tab => 'global', group => 'colors', type => 'color', default => '#2b5c8a', token => '--cel-primary' },
    { key => 'color_accent',     tab => 'global', group => 'colors', type => 'color', default => '#c8702a', token => '--cel-accent' },
    { key => 'color_text',       tab => 'global', group => 'colors', type => 'color', default => '#1f2328', token => '--cel-text' },
    { key => 'color_background', tab => 'global', group => 'colors', type => 'color', default => '#ffffff', token => '--cel-bg' },
    { key => 'color_link',       tab => 'global', group => 'colors', type => 'color', default => '', token => '--cel-link', inherits => 'color_primary' },

    { key => 'font_body',    tab => 'global', group => 'typography', type => 'select', default => 'theme', options => \@FONT_OPTIONS,
      token => '--cel-font-body', font => '--cel-theme-font-body' },
    { key => 'font_heading', tab => 'global', group => 'typography', type => 'select', default => 'theme', options => \@FONT_OPTIONS,
      token => '--cel-font-heading', font => '--cel-theme-font-heading' },
    { key => 'text_size',    tab => 'global', group => 'typography', type => 'number', default => 100, min => 80, max => 150, unit => '%',
      token => '--cel-text-size' },

    { key => 'radius', tab => 'global', group => 'general', type => 'number', default => 6, min => 0, max => 24, unit => 'px', token => '--cel-radius' },

    # Area overrides. Empty value = inherit from the Global tab.
    { key => 'header_bg',   tab => 'navbar', group => 'navbar', type => 'color', default => '', token => '--cel-header-bg',   inherits => 'color_primary' },
    { key => 'header_text', tab => 'navbar', group => 'navbar', type => 'color', default => '', token => '--cel-header-text', inherits => 'on_primary' },

    { key => 'footer_bg',   tab => 'footer', group => 'footer', type => 'color', default => '', token => '--cel-footer-bg',   inherits => 'color_primary' },
    { key => 'footer_text', tab => 'footer', group => 'footer', type => 'color', default => '', token => '--cel-footer-text', inherits => 'on_primary' },
);

our %SETTING = map { $_->{key} => $_ } @SETTINGS;

# Values Celebrían works out for itself. Settings can inherit from these
# like any other setting, but they never appear on the config page.
our %DERIVED = (
    on_primary => { token => '--cel-on-primary' },
    on_accent  => { token => '--cel-on-accent' },
);

# ---------------------------------------------------------------------------
# Plugin basics
# ---------------------------------------------------------------------------

sub new {
    my ( $class, $args ) = @_;
    $args->{metadata} = $metadata;
    $args->{metadata}->{class} = $class;
    return $class->SUPER::new($args);
}

sub install {
    my ( $self, $args ) = @_;
    return 1;
}

# Runs when the plugin version changes. Migrate saved settings here when
# $SETTINGS_VERSION goes up.
sub upgrade {
    my ( $self, $args ) = @_;
    $self->store_data( { settings_version => $SETTINGS_VERSION } );
    return 1;
}

# Celebrían only ever writes its own plugin_data, so there is nothing
# outside the plugin to clean up.
sub uninstall {
    my ( $self, $args ) = @_;
    return 1;
}

# ---------------------------------------------------------------------------
# Settings
# ---------------------------------------------------------------------------

# Saved settings, cleaned, with defaults filled in for anything not saved yet.
# With a branchcode: the all-libraries values with that library's
# customizations laid on top.
sub settings {
    my ( $self, $branch ) = @_;
    my %values = map { $_->{key} => $_->{default} } @SETTINGS;

    my @layers = ( eval { from_json( $self->retrieve_data('settings') // '{}' ) } || {} );
    push @layers, $self->branch_overrides->{$branch} || {} if $branch;

    for my $layer (@layers) {
        for my $s (@SETTINGS) {
            next unless exists $layer->{ $s->{key} };
            next if $s->{global} && $layer != $layers[0];
            $values{ $s->{key} } = _clean_setting( $s, $layer->{ $s->{key} } );
        }
    }
    return \%values;
}

# { BRANCHCODE => { key => value, ... }, ... }, only the customized keys.
sub branch_overrides {
    my ($self) = @_;
    my $overrides = eval { from_json( $self->retrieve_data('branch_settings') // '{}' ) };
    return ref $overrides eq 'HASH' ? $overrides : {};
}

# The library the OPAC is showing, by the same rule Koha uses for
# per-library OPACUserCSS: the logged-in patron's library, otherwise
# OPAC_BRANCH_DEFAULT from the web server config (one per OPAC domain).
sub _current_branch {
    my $branch = eval { C4::Context::mybranch() } || $ENV{OPAC_BRANCH_DEFAULT} || '';
    return $branch =~ /^[A-Za-z0-9_-]+$/ ? $branch : '';
}

# ---------------------------------------------------------------------------
# Config page
# ---------------------------------------------------------------------------

sub configure {
    my ( $self, $args ) = @_;
    my $cgi = $self->{cgi};
    my $op  = $cgi->param('op') // '';
    my $saved;

    # Which library is being edited; '' means all libraries.
    my $branch = $cgi->param('library') // '';
    $branch = '' unless $branch && Koha::Libraries->find($branch);

    # Koha CSRF: POSTs must send op=cud-* plus the csrf token.
    if ( $op eq 'cud-save' && !$branch ) {
        my %new;
        for my $s (@SETTINGS) {
            my $raw = $cgi->param( $s->{key} );
            # Overrides only count when their "override" box is checked.
            $raw = '' if $s->{inherits} && !$cgi->param( $s->{key} . '_override' );
            $new{ $s->{key} } = _clean_setting( $s, $raw );
        }
        $self->store_data(
            {
                settings         => to_json( \%new ),
                settings_version => $SETTINGS_VERSION,
            }
        );
        $saved = 'all';
    }
    elsif ( $op eq 'cud-save' && $branch ) {
        # Only settings whose "Customize" box is ticked are stored for the
        # library; everything else keeps following the all-libraries value.
        my %custom;
        for my $s ( grep { !$_->{global} } @SETTINGS ) {
            next unless $cgi->param( $s->{key} . '_customize' );
            $custom{ $s->{key} } = _clean_setting( $s, scalar $cgi->param( $s->{key} ) );
        }
        my $all = $self->branch_overrides;
        if (%custom) { $all->{$branch} = \%custom } else { delete $all->{$branch} }
        $self->store_data( { branch_settings => to_json($all) } );
        $saved = 'library';
    }
    elsif ( $op eq 'cud-reset-library' && $branch ) {
        my $all = $self->branch_overrides;
        delete $all->{$branch};
        $self->store_data( { branch_settings => to_json($all) } );
        $saved = 'reset';
    }

    # "Save & Exit" goes back to the plugins page; "Save & continue" stays here
    return $self->go_home
        if $op eq 'cud-save' && ( $cgi->param('after') // '' ) eq 'exit';

    my $overrides = $self->branch_overrides;
    my @libraries = map {
        {
            code       => $_->branchcode,
            name       => $_->branchname,
            customized => exists $overrides->{ $_->branchcode } ? 1 : 0,
        }
    } Koha::Libraries->search( {}, { order_by => 'branchname' } )->as_list;

    my $values   = $self->settings($branch);
    # On a library's page: what each setting is for all libraries, shown as
    # "Same as all libraries: ..."
    my $all_values = $branch ? $self->settings : $values;
    my $template = $self->get_template( { file => 'configure.tt' } );
    $template->param(
        layout    => _config_layout($branch),
        all_values => { %$all_values, %{ _derived_values($all_values) } },
        values    => { %$values, %{ _derived_values($values) } },
        library   => $branch,
        custom    => $branch ? ( $overrides->{$branch} || {} ) : {},
        libraries => \@libraries,
        saved     => $saved,
    );
    $self->output_html( $template->output() );
}

# ---------------------------------------------------------------------------
# OPAC hooks. Built on each page view: two small plugin_data reads and one
# small file read, so there's no cache to keep in sync. Edits to the config
# page or to celebrian.css show up on the next page load.
# ---------------------------------------------------------------------------

sub opac_head {
    my ($self) = @_;
    my $values = $self->settings( _current_branch() );
    return '' unless $values->{theme_enabled};

    my $css = _css_tokens($values);

    # Only replace the Koha logo when a library has given us one.
    if ( $values->{logo_url} ) {
        $css .= qq{\n#logo, #logo a { width: var(--cel-logo-width); }}
              . qq{\n#logo { background: transparent url("$values->{logo_url}") no-repeat left center / contain; }}
              . qq{\n#logo a { padding-top: var(--cel-logo-height); }};
    }

    # The stylesheet is inlined rather than linked: Koha's API refuses
    # plugin static files when the browser sends an expired or invalid
    # login cookie, which would drop the theme for those patrons.
    my $sheet = _inline( eval { $self->mbf_read('css/celebrian.css') } );

    # The chosen theme loads after the base stylesheet so it can restyle it.
    # _clean_setting has already checked it's one of the files in themes/.
    my $theme = $values->{layout_theme} eq 'none' ? ''
              : _inline( eval { $self->mbf_read("themes/$values->{layout_theme}.css") } );

    # With Koha's Content-Security-Policy on, inline <style> needs the
    # per-request nonce or the browser drops it.
    my $nonce = eval {
        require Koha::ContentSecurityPolicy;
        my $csp = Koha::ContentSecurityPolicy->new;
        $csp->is_enabled ? $csp->get_nonce : undef;
    };
    my $attr = ( $nonce && $nonce =~ /^[A-Za-z0-9+\/=_-]+$/ ) ? qq{ nonce="$nonce"} : '';

    return qq{<style id="celebrian-tokens"$attr>\n$css\n</style>\n}
         . qq{<style id="celebrian-base"$attr>\n$sheet\n</style>\n}
         . ( $theme ? qq{<style id="celebrian-layout-theme"$attr>\n$theme\n</style>\n} : '' );
}

# CSS file contents, safe to put inside a <style> element.
sub _inline {
    my ($css) = @_;
    $css //= '';
    $css =~ s{</style}{<\\/style}gi;
    return $css;
}

# Every themes/<id>.css file, named by the "Name:" line in its header
# comment. Adding a theme means adding a file; no code changes.
our $THEME_DIR = dirname(__FILE__) . '/Celebrian/themes';

sub _theme_options {
    my @options = ( ['none'] );    # its name is in configure.tt
    opendir my $dh, $THEME_DIR or return \@options;
    for my $file ( sort grep { /^[a-z0-9_-]+\.css$/ } readdir $dh ) {
        my ($id) = $file =~ /^(.+)\.css$/;
        my $name = $id;
        if ( open my $fh, '<:encoding(UTF-8)', "$THEME_DIR/$file" ) {
            local $/ = \2048;    # the header is at the top; don't read the whole file
            my $head = <$fh> // '';
            $name = $1 if $head =~ /^\s*Name:\s*(.+?)\s*$/m;
        }
        push @options, [ $id => $name ];
    }
    closedir $dh;
    return \@options;
}

# :where() gives the token block zero specificity, so a library's own
# :root { --cel-... } in OPACUserCSS still wins even though plugin output
# loads after it.
sub _css_tokens {
    my ($values) = @_;
    my @lines;
    for my $s ( grep { $_->{token} } @SETTINGS ) {
        my $v = $values->{ $s->{key} };
        if ( ( !defined $v || $v eq '' ) && $s->{inherits} ) {
            push @lines, "$s->{token}: var(" . _parent( $s->{inherits} )->{token} . ");";
            next;
        }
        # "Theme's font" uses whatever the theme declares, falling back to
        # the system font when there's no theme or it declares none.
        $v = $v eq 'theme' ? "var($s->{font}, $FONT_STACKS{system})" : $FONT_STACKS{$v} if $s->{font};
        $v .= $s->{unit}      if $s->{unit};
        push @lines, "$s->{token}: $v;";
    }

    my $derived = _derived_values($values);
    push @lines, "$DERIVED{$_}{token}: $derived->{$_};" for sort keys %DERIVED;

    return ":where(:root) {\n  " . join( "\n  ", @lines ) . "\n}";
}

sub _parent { $SETTING{ $_[0] } || $DERIVED{ $_[0] } }

sub _derived_values {
    my ($values) = @_;
    return {
        on_primary => _readable_on( $values->{color_primary} ),
        on_accent  => _readable_on( $values->{color_accent} ),
    };
}

# White or near-black, whichever has more contrast against $hex (WCAG luminance).
sub _readable_on {
    my ($hex) = @_;
    my @c = map { hex($_) / 255 } ( $hex // '#000000' ) =~ /^#(..)(..)(..)$/;
    return '#ffffff' unless @c == 3;
    my @lin = map { $_ <= 0.04045 ? $_ / 12.92 : ( ( $_ + 0.055 ) / 1.055 )**2.4 } @c;
    my $L = 0.2126 * $lin[0] + 0.7152 * $lin[1] + 0.0722 * $lin[2];
    my $dark = 0.0137;    # luminance of #1f2328
    return ( 1.05 / ( $L + 0.05 ) ) >= ( ( $L + 0.05 ) / ( $dark + 0.05 ) ) ? '#ffffff' : '#1f2328';
}

# A safe value for one setting; falls back to the default when input is bad.
sub _clean_setting {
    my ( $s, $raw ) = @_;
    $raw = '' unless defined $raw;
    $raw =~ s/^\s+|\s+$//g;
    my $t = $s->{type};

    return $raw ? 1 : 0 if $t eq 'boolean';

    if ( $t eq 'color' ) {
        return '' if $raw eq '' && $s->{inherits};
        return lc $raw if $raw =~ /^#[0-9a-f]{6}$/i;
        return $s->{default};
    }
    if ( $t eq 'number' ) {
        return $s->{default} unless $raw =~ /^\d+(\.\d+)?$/;
        return $s->{min} if defined $s->{min} && $raw < $s->{min};
        return $s->{max} if defined $s->{max} && $raw > $s->{max};
        return $raw + 0;
    }
    if ( $t eq 'select' ) {
        my %ok = map { $_->[0] => 1 } @{ _options($s) };
        return $ok{$raw} ? $raw : $s->{default};
    }
    if ( $t eq 'url' ) {
        return $raw if $raw eq '' || $raw =~ m{^(https?://|/)[^\s"'<>()]*$};
        return $s->{default};
    }
    return $raw;
}

# A select's choices; themes are looked up from disk each time.
sub _options {
    my ($s) = @_;
    return ref $s->{options} eq 'CODE' ? $s->{options}->() : $s->{options};
}

# Tabs -> groups -> settings, in order, for configure.tt. On a library's
# page, settings that apply to all libraries are left out, along with any
# tab they leave empty.
sub _config_layout {
    my ($library) = @_;
    my @out;
    for my $tab (@TABS) {
        my @items = grep { $_->{tab} eq $tab && !( $library && $_->{global} ) } @SETTINGS;
        next unless @items;
        my ( @groups, %group );
        for my $s (@items) {
            my $g = $s->{group} // '';
            unless ( $group{$g} ) {
                $group{$g} = { id => $g, settings => [] };
                push @groups, $group{$g};
            }
            my %item = %$s;
            $item{options} = _options($s) if $s->{options};
            push @{ $group{$g}{settings} }, \%item;
        }
        push @out, {
            id          => $tab,
            groups      => \@groups,
            has_inherit => ( grep { $_->{inherits} } @items ) ? 1 : 0,
        };
    }
    return \@out;
}

1;
