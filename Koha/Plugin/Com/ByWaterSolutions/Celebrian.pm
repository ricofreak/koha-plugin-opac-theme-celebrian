package Koha::Plugin::Com::ByWaterSolutions::Celebrian;

use Modern::Perl;
use utf8;

use base qw(Koha::Plugins::Base);

use CGI;
use JSON qw(to_json from_json);
use File::Basename qw(dirname);
use C4::Context;
use Koha::Libraries;

our $VERSION = "0.0.2";

our $metadata = {
    name            => 'Celebrían',
    author          => 'Lucas Gass, ByWater Solutions',
    description     => 'Koha OPAC theme and components',
    date_authored   => '2026-10-03',
    date_updated    => '2026-12-23',
    minimum_version => '25.05',
    maximum_version => undef,
    version         => $VERSION,
};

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

# contrast: the setting this color is read against, for the contrast badge on
# the config page. 'auto' means the automatic black or white text.
our @SETTINGS = (

    # Plugin-wide switches, on the themes list page rather than in a theme
    { key => 'theme_enabled',      type => 'boolean', default => 0, global => 1 },

    # Shown above the tabs, next to the theme's name
    { key => 'layout_theme', tab => 'theme', type => 'select', default => 'none', options => \&_theme_options },

    # Global tab
    { key => 'logo_url',    tab => 'global', group => 'logo', type => 'url',    default => '' },
    { key => 'logo_height', tab => 'global', group => 'logo', type => 'number', default => 50,  min => 20, max => 150, unit => 'px', token => '--cel-logo-height' },
    { key => 'logo_width',  tab => 'global', group => 'logo', type => 'number', default => 200, min => 40, max => 500, unit => 'px', token => '--cel-logo-width' },

    { key => 'color_primary',    tab => 'global', group => 'colors', type => 'color', default => '#2b5c8a', token => '--cel-primary', contrast => 'auto' },
    { key => 'color_accent',     tab => 'global', group => 'colors', type => 'color', default => '#c8702a', token => '--cel-accent', contrast => 'auto' },
    { key => 'color_text',       tab => 'global', group => 'colors', type => 'color', default => '#1f2328', token => '--cel-text', contrast => 'color_background' },
    { key => 'color_background', tab => 'global', group => 'colors', type => 'color', default => '#ffffff', token => '--cel-bg', contrast => 'color_text' },
    { key => 'color_link',       tab => 'global', group => 'colors', type => 'color', default => '', token => '--cel-link', inherits => 'color_primary', contrast => 'color_background' },

    { key => 'font_body',    tab => 'global', group => 'typography', type => 'select', default => 'theme', options => \@FONT_OPTIONS,
      token => '--cel-font-body', font => '--cel-theme-font-body' },
    { key => 'font_heading', tab => 'global', group => 'typography', type => 'select', default => 'theme', options => \@FONT_OPTIONS,
      token => '--cel-font-heading', font => '--cel-theme-font-heading' },
    { key => 'text_size',    tab => 'global', group => 'typography', type => 'number', default => 100, min => 80, max => 150, unit => '%',
      token => '--cel-text-size' },

    { key => 'radius', tab => 'global', group => 'general', type => 'number', default => 6, min => 0, max => 24, unit => 'px', token => '--cel-radius' },

    # Area overrides. Empty value = inherit from the Global tab.
    { key => 'header_bg',   tab => 'navbar', group => 'navbar', type => 'color', default => '', token => '--cel-header-bg',   inherits => 'color_primary', contrast => 'header_text' },
    { key => 'header_text', tab => 'navbar', group => 'navbar', type => 'color', default => '', token => '--cel-header-text', inherits => 'on_primary', contrast => 'header_bg' },

    { key => 'footer_bg',   tab => 'footer', group => 'footer', type => 'color', default => '', token => '--cel-footer-bg',   inherits => 'color_primary', contrast => 'footer_text' },
    { key => 'footer_text', tab => 'footer', group => 'footer', type => 'color', default => '', token => '--cel-footer-text', inherits => 'on_primary', contrast => 'footer_bg' },
);

our %SETTING = map { $_->{key} => $_ } @SETTINGS;

# Values Celebrían works out for itself. Settings can inherit from these
# like any other setting, but they never appear on the config page.
our %DERIVED = (
    on_primary => { token => '--cel-on-primary' },
    on_accent  => { token => '--cel-on-accent' },
);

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

sub uninstall {
    my ( $self, $args ) = @_;
    return 1;
}

# ---------------------------------------------------------------------------
# Settings
# ---------------------------------------------------------------------------

# The default theme is stored as 'settings' and covers every library. Other
# themes store only what they change from it.

# A theme's settings, cleaned: Celebrían's own defaults, then the default
# theme, then the given theme's changes.
sub settings {
    my ( $self, $theme ) = @_;
    my %values = map { $_->{key} => $_->{default} } @SETTINGS;

    my $default = $self->_saved_settings;
    my $changes = $theme ? $theme->{settings} : {};
    for my $s (@SETTINGS) {
        my $key = $s->{key};
        $values{$key} = _clean_setting( $s, $default->{$key} ) if exists $default->{$key};
        $values{$key} = _clean_setting( $s, $changes->{$key} ) if exists $changes->{$key} && !$s->{global};
    }
    return \%values;
}

sub _saved_settings {
    my ($self) = @_;
    my $saved = eval { from_json( $self->retrieve_data('settings') // '{}' ) };
    return ref $saved eq 'HASH' ? $saved : {};
}

# { id => { name => ..., libraries => [branchcodes], settings => { key => value } } }
sub themes {
    my ($self) = @_;
    my $themes = eval { from_json( $self->retrieve_data('themes') // '{}' ) };
    return ref $themes eq 'HASH' ? $themes : {};
}

# The theme a library uses, or undef for the default theme.
sub _theme_for_library {
    my ( $themes, $branch ) = @_;
    for my $id ( sort { $a <=> $b } keys %$themes ) {
        return $themes->{$id} if grep { $_ eq $branch } @{ $themes->{$id}{libraries} };
    }
    return;
}

# The library the OPAC is showing, by the same rule Koha uses for
# per-library OPACUserCSS: the logged-in patron's library, otherwise
# OPAC_BRANCH_DEFAULT from the web server config (one per OPAC domain).
sub _current_branch {
    my $branch = eval { C4::Context::mybranch() } || $ENV{OPAC_BRANCH_DEFAULT} || '';
    return $branch =~ /^[A-Za-z0-9_-]+$/ ? $branch : '';
}

sub configure {
    my ( $self, $args ) = @_;
    my $cgi = $self->{cgi};
    my $op  = $cgi->param('op') // '';
    my $id  = $cgi->param('theme_id') // '';    # a number, 'default', or '' for a new theme

    my $themes = $self->themes;
    return $self->_back( { message => 'not_found' } )
        if $id ne '' && $id ne 'default' && !$themes->{$id};

    # Koha CSRF: POSTs must send op=cud-* plus the csrf token.
    if ( $op eq 'cud-save_settings' ) {
        my $settings = $self->_saved_settings;
        $settings->{ $_->{key} } = _clean_setting( $_, scalar $cgi->param( $_->{key} ) ) for grep { $_->{global} } @SETTINGS;
        $self->store_data( { settings => to_json($settings) } );
        return $self->_back( { message => 'settings_saved' } );
    }
    if ( $op eq 'cud-save' ) {
        my $saved_id = $self->_save_theme( $id, $themes )
            or return $self->_back( { message => 'name_required' } );
        return $self->_back(
            {
                message => 'theme_saved',
                $cgi->param('continue') ? ( op => 'add_form', theme_id => $saved_id ) : (),
            }
        );
    }
    if ( $op eq 'cud-delete' && $themes->{$id} ) {
        delete $themes->{$id};
        $self->store_data( { themes => to_json($themes) } );
        return $self->_back( { message => 'theme_deleted' } );
    }

    my $template = $self->get_template( { file => 'configure.tt' } );
    $template->param( message => scalar $cgi->param('message') );

    if ( $op eq 'add_form' ) {
        my $copy  = $cgi->param('copy_from') // '';
        my $theme = $themes->{$id} || $themes->{$copy};
        my $is_default = $id eq 'default';
        $template->param(
            op         => 'add_form',
            theme_id   => $id,
            is_default => $is_default,
            name       => $themes->{$id} ? $theme->{name} : '',
            copied     => $copy ne '' ? 1 : 0,
            libraries  => $is_default ? [] : _library_choices( $id, $themes ),
            layout     => $self->_config_layout( $theme, $is_default ),
        );
    }
    elsif ( $op eq 'delete_confirm' && $themes->{$id} ) {
        $template->param( op => 'delete_confirm', saved_theme => _theme_summary( $id, $themes->{$id} ) );
    }
    else {
        my $values = $self->settings;
        $template->param(
            op     => 'list',
            themes => [
                map { _theme_summary( $_, $themes->{$_} ) }
                sort { lc $themes->{$a}{name} cmp lc $themes->{$b}{name} || $a <=> $b } keys %$themes
            ],
            switches => [ map { { key => $_->{key}, value => $values->{ $_->{key} } } } grep { $_->{global} } @SETTINGS ],
        );
    }
    $self->output_html( $template->output() );
}

sub _back {
    my ( $self, $params ) = @_;
    my %query = ( class => ref $self, method => 'configure', %$params );
    my $query = join '&', map { "$_=" . CGI::escape( $query{$_} ) } sort keys %query;
    print $self->{cgi}->redirect("/cgi-bin/koha/plugins/run.pl?$query");
    return;
}

sub _save_theme {
    my ( $self, $id, $themes ) = @_;
    my $cgi = $self->{cgi};

    # "Use default" ticked: the theme stores nothing for that setting. In the
    # default theme, only colors that follow another color have the box.
    my %new;
    for my $s ( grep { !$_->{global} } @SETTINGS ) {
        my $use_default = $cgi->param("$s->{key}_default");
        if ( $id eq 'default' ) {
            $new{ $s->{key} } = $use_default && $s->{inherits} ? '' : _clean_setting( $s, scalar $cgi->param( $s->{key} ) );
        }
        elsif ( !$use_default && defined $cgi->param( $s->{key} ) ) {
            $new{ $s->{key} } = _clean_setting( $s, scalar $cgi->param( $s->{key} ) );
        }
    }

    if ( $id eq 'default' ) {
        my $settings = { %{ $self->_saved_settings }, %new };
        $self->store_data( { settings => to_json($settings) } );
        return $id;
    }

    my $name = $cgi->param('theme_name') // '';
    $name =~ s/^\s+|\s+$//g;
    return if $name eq '';

    my %picked = map { $_ => 1 } grep { Koha::Libraries->find($_) } $cgi->multi_param('libraries');

    # A library uses one theme, so picking it here takes it off any other.
    for my $other ( values %$themes ) {
        $other->{libraries} = [ grep { !$picked{$_} } @{ $other->{libraries} } ];
    }

    if ( $id eq '' ) {
        my ($last) = sort { $b <=> $a } keys %$themes;
        $id = ( $last // 0 ) + 1;
    }
    $themes->{$id} = { name => substr( $name, 0, 100 ), libraries => [ sort keys %picked ], settings => \%new };
    $self->store_data( { themes => to_json($themes) } );
    return $id;
}

# What the list and delete pages show about a theme.
sub _theme_summary {
    my ( $id, $theme ) = @_;
    return {
        id        => $id,
        name      => $theme->{name},
        libraries => [ map { my $l = Koha::Libraries->find($_); $l ? $l->branchname : () } @{ $theme->{libraries} } ],
        changes   => [ grep { exists $theme->{settings}{$_} } map { $_->{key} } @SETTINGS ],
    };
}

sub _library_choices {
    my ( $id, $themes ) = @_;
    my $this = $themes->{$id};
    return [
        map {
            my $current = _theme_for_library( $themes, $_->branchcode );
            my $mine    = $this && $current && $current == $this;
            {
                code        => $_->branchcode,
                name        => $_->branchname,
                selected    => $mine ? 1 : 0,
                other_theme => $current && !$mine ? $current->{name} : '',
            }
        } Koha::Libraries->search( {}, { order_by => 'branchname' } )->as_list
    ];
}

sub opac_head {
    my ($self) = @_;
    my $values = $self->settings( _theme_for_library( $self->themes, _current_branch() ) );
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

sub _inline {
    my ($css) = @_;
    $css //= '';
    $css =~ s{</style}{<\\/style}gi;
    return $css;
}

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

sub _readable_on {
    my ($hex) = @_;
    my @c = map { hex($_) / 255 } ( $hex // '#000000' ) =~ /^#(..)(..)(..)$/;
    return '#ffffff' unless @c == 3;
    my @lin = map { $_ <= 0.04045 ? $_ / 12.92 : ( ( $_ + 0.055 ) / 1.055 )**2.4 } @c;
    my $L = 0.2126 * $lin[0] + 0.7152 * $lin[1] + 0.0722 * $lin[2];
    my $dark = 0.0137;    # luminance of #1f2328
    return ( 1.05 / ( $L + 0.05 ) ) >= ( ( $L + 0.05 ) / ( $dark + 0.05 ) ) ? '#ffffff' : '#1f2328';
}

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

sub _options {
    my ($s) = @_;
    return ref $s->{options} eq 'CODE' ? $s->{options}->() : $s->{options};
}

sub _config_layout {
    my ( $self, $theme, $is_default ) = @_;
    my $values   = $self->settings($theme);
    my $defaults = $self->settings;
    my $derived  = _derived_values($values);

    my @out;
    for my $tab ( 'theme', @TABS ) {
        my @items = grep { !$_->{global} && $_->{tab} eq $tab } @SETTINGS;
        next unless @items;
        my ( @groups, %group );
        for my $s (@items) {
            my $g = $s->{group} // '';
            unless ( $group{$g} ) {
                $group{$g} = { id => $g, settings => [] };
                push @groups, $group{$g};
            }
            my $key   = $s->{key};
            my %item  = %$s;
            my $value = $values->{$key};
            $item{options}     = _options($s) if $s->{options};
            $item{has_default} = !$is_default || $s->{inherits} ? 1 : 0;
            $item{default}     = $is_default ? '' : $defaults->{$key};
            $item{is_default}  = $is_default ? $value eq '' : !( $theme && exists $theme->{settings}{$key} );
            $item{value}       = $value eq '' && $s->{inherits} ? $values->{ $s->{inherits} } // $derived->{ $s->{inherits} } : $value;
            push @{ $group{$g}{settings} }, \%item;
        }
        push @out, { id => $tab, groups => \@groups };
    }
    return \@out;
}

1;

