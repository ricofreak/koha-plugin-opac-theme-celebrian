package Koha::Plugin::Com::ByWaterSolutions::Celebrian;

use Modern::Perl;
use utf8;

use base qw(Koha::Plugins::Base);

use CGI;
use JSON qw(to_json from_json);
use File::Basename qw(dirname);
use Template;
use C4::Context;
use Koha::Libraries;

use C4::Scrubber;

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

# These are the settings for the config page
# key      = name of the setting
# type     = form field type: boolean, color (hex), number, select, text, or url (for images)
# default  = the default value with Celebrían turned on but nothing else configured
# global   = set to 1 if the setting is for the whole plugin and can't be changed per theme
# min, max = lowest and highest number allowed
# unit     = px or %, added after the number in the CSS
# options  = the choices for a select
# token    = the CSS variable it sets, e.g. --cel-primary
# font     = the CSS variable for the layout style's own font, used when 'theme' is picked
# area     = part of the page this color is for, only used when that area is set to its own colors
our @SETTINGS = (
    # The main on or off switch for the plugin
    {
        key     => 'theme_enabled',
        type    => 'boolean',
        default => 0,
        global  => 1,
    },

    # layout 
    {
        key     => 'layout_theme',
        type    => 'select',
        default => 'none',
        options => \&_theme_options,
    },

    # library name
    {
        key     => 'library_name',
        type    => 'text',
        default => '',
    },
    {
        key     => 'library_name_position',
        type    => 'select',
        default => 'header',
        options => [ ['header'], ['below'] ],
    },

    # Logo
    {
        key     => 'logo_url',
        type    => 'url',
        default => '',
    },
    {
        key     => 'logo_height',
        type    => 'number',
        default => 50,
        min     => 20,
        max     => 150,
        unit    => 'px',
        token   => '--cel-logo-height',
    },
    {
        key     => 'logo_width',
        type    => 'number',
        default => 200,
        min     => 40,
        max     => 500,
        unit    => 'px',
        token   => '--cel-logo-width',
    },

    # Colors
    {
        key     => 'color_primary',
        type    => 'color',
        default => '#2b5c8a',
        token   => '--cel-primary',
    },
    {
        key     => 'color_accent',
        type    => 'color',
        default => '#c8702a',
        token   => '--cel-accent',
    },
    {
        key     => 'color_text',
        type    => 'color',
        default => '#1f2328',
        token   => '--cel-text',
    },
    {
        key     => 'color_background',
        type    => 'color',
        default => '#ffffff',
        token   => '--cel-bg',
    },
    {
        key     => 'color_link',
        type    => 'color',
        default => '#2b5c8a',
        token   => '--cel-link',
    },

    # Fonts and text
    {
        key     => 'font_body',
        type    => 'select',
        default => 'theme',
        options => [ map { [$_] } qw( theme system serif humanist mono ) ],
        token   => '--cel-font-body',
        font    => '--cel-theme-font-body',
    },
    {
        key     => 'font_heading',
        type    => 'select',
        default => 'theme',
        options => [ map { [$_] } qw( theme system serif humanist mono ) ],
        token   => '--cel-font-heading',
        font    => '--cel-theme-font-heading',
    },
    {
        key     => 'text_size',
        type    => 'number',
        default => 100,
        min     => 80,
        max     => 150,
        unit    => '%',
        token   => '--cel-text-size',
    },

    # Rounded corners
    {
        key     => 'radius',
        type    => 'number',
        default => 6,
        min     => 0,
        max     => 24,
        unit    => 'px',
        token   => '--cel-radius',
    },

    # Header
    {
        key     => 'header_bg',
        type    => 'color',
        default => '#2b5c8a',
        token   => '--cel-header-bg',
        area    => 'header',
    },
    {
        key     => 'header_text',
        type    => 'color',
        default => '#ffffff',
        token   => '--cel-header-text',
        area    => 'header',
    },

    # Main search bar
    {
        key     => 'search_bg',
        type    => 'color',
        default => '#eaeff3',
        token   => '--cel-search-bg',
        area    => 'search',
    },
    {
        key     => 'search_text',
        type    => 'color',
        default => '#1f2328',
        token   => '--cel-search-text',
        area    => 'search',
    },
    {
        key     => 'search_placeholder',
        type    => 'text',
        default => '',
    },

    # More searches
    {
        key     => 'moresearches_bg',
        type    => 'color',
        default => '#ffffff',
        token   => '--cel-moresearches-bg',
        area    => 'moresearches',
    },
    {
        key     => 'moresearches_text',
        type    => 'color',
        default => '#2b5c8a',
        token   => '--cel-moresearches-text',
        area    => 'moresearches',
    },

    # Login box
    {
        key     => 'login_bg',
        type    => 'color',
        default => '#ffffff',
        token   => '--cel-login-bg',
        area    => 'login',
    },
    {
        key     => 'login_text',
        type    => 'color',
        default => '#1f2328',
        token   => '--cel-login-text',
        area    => 'login',
    },

    # Breadcrumbs
    {
        key     => 'breadcrumb_bg',
        type    => 'color',
        default => '#f3f3f3',
        token   => '--cel-breadcrumb-bg',
        area    => 'breadcrumb',
    },
    {
        key     => 'breadcrumb_text',
        type    => 'color',
        default => '#2b5c8a',
        token   => '--cel-breadcrumb-text',
        area    => 'breadcrumb',
    },

    # Footer
    {
        key     => 'footer_bg',
        type    => 'color',
        default => '#2b5c8a',
        token   => '--cel-footer-bg',
        area    => 'footer',
    },
    {
        key     => 'footer_text',
        type    => 'color',
        default => '#ffffff',
        token   => '--cel-footer-text',
        area    => 'footer',
    },

    # Page layout
    {
        key     => 'page_full_width',
        type    => 'boolean',
        default => 0,
    },
    {
        key     => 'hide_breadcrumbs',
        type    => 'boolean',
        default => 0,
    },
    {
        key     => 'moresearches_size',
        type    => 'number',
        default => 100,
        min     => 60,
        max     => 200,
    },

    # Covers in search results, 0 leaves the size alone
    {
        key     => 'cover_width',
        type    => 'number',
        default => 0,
        min     => 0,
        max     => 400,
    },
    {
        key     => 'cover_height',
        type    => 'number',
        default => 0,
        min     => 0,
        max     => 600,
    },
    {
        key     => 'cover_padding',
        type    => 'number',
        default => 0,
        min     => 0,
        max     => 40,
    },
    {
        key     => 'cover_border',
        type    => 'boolean',
        default => 0,
    },
    {
        key     => 'cover_shadow',
        type    => 'boolean',
        default => 0,
    },

    # Buttons
    {
        key     => 'action_buttons',
        type    => 'boolean',
        default => 0,
    },
    {
        key     => 'online_buttons',
        type    => 'boolean',
        default => 0,
    },

    # Parts of each search result: show it, hide its label, or hide it
    (
        map { +{ key => "result_$_", type => 'select', default => 'show', options => [ ['show'], ['nolabel'], ['hide'] ] } }
            qw( availability online_resources edition type publisher other_title diss_note ratings )
    ),
    {
        key     => 'hide_responsibility',
        type    => 'boolean',
        default => 0,
    },

    # Search filters to hide
    (
        map { +{ key => "hide_facet_$_", type => 'boolean', default => 0 } }
            qw( availability author collection holding itype location series place topic title )
    ),

    # Whether each area follows the main colors (0) or has its own (1)
    (
        map { +{ key => "${_}_custom", type => 'boolean', default => 0 } }
            qw( header search moresearches login breadcrumb footer )
    ),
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

sub settings {
    my ( $self, $theme ) = @_;
    my %values = map { $_->{key} => $_->{default} } @SETTINGS;

    my $default = $self->_saved_settings;
    my $changes = $theme ? $theme->{settings} : {};

    # Themes saved before areas could follow the main colors: an area keeps
    # its own colors if they had been changed.
    for my $saved ( $default, $changes ) {
        for my $s ( grep { $_->{area} } @SETTINGS ) {
            my $custom = "$s->{area}_custom";
            next if exists $saved->{$custom} || !defined $saved->{ $s->{key} };
            $values{$custom} = 1 if lc $saved->{ $s->{key} } ne $s->{default};
        }
    }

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

sub themes {
    my ($self) = @_;
    my $themes = eval { from_json( $self->retrieve_data('themes') // '{}' ) };
    return ref $themes eq 'HASH' ? $themes : {};
}

sub _theme_for_library {
    my ( $themes, $branch ) = @_;
    for my $id ( sort { $a <=> $b } keys %$themes ) {
        return $themes->{$id} if grep { $_ eq $branch } @{ $themes->{$id}{libraries} };
    }
    return;
}

# for determining the correct branch of the OPAC user 
# if logged in use the enviromental variable to determine brach 
# fall back to the apache setting OPAC_BRANCH_DEFAULT
# or fallback to the all library branch and theme 
sub _current_branch {
    my $branch = eval { C4::Context::mybranch() } || $ENV{OPAC_BRANCH_DEFAULT} || '';
    return $branch =~ /^[A-Za-z0-9_-]+$/ ? $branch : '';
}

# the configure page 
sub configure {
    my ( $self, $args ) = @_;
    my $cgi = $self->{cgi};
    my $op  = $cgi->param('op') // '';
    my $id  = $cgi->param('theme_id') // '';    # a number, 'default', or '' for a new theme

    my $themes = $self->themes;
    return $self->_back( { message => 'not_found' } )
        if $id ne '' && $id ne 'default' && !$themes->{$id};

    # deal with Koha CSRF 
    if ( $op eq 'cud-save_settings' ) {
        my $settings = $self->_saved_settings;
        $settings->{ $_->{key} } = _clean_setting( $_, scalar $cgi->param( $_->{key} ) ) for grep { $_->{global} } @SETTINGS;
        my $active = $cgi->param('active_theme') // '';
        $self->store_data( { settings => to_json($settings), active_theme => $themes->{$active} ? $active : '' } );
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
        $self->store_data( { active_theme => '' } ) if $id eq ( $self->retrieve_data('active_theme') // '' );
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
            fields     => $self->_form_fields($theme),
        );
    }
    elsif ( $op eq 'delete_confirm' && $themes->{$id} ) {
        $template->param( op => 'delete_confirm', saved_theme => { id => $id, %{ $themes->{$id} } } );
    }
    else {
        $template->param(
            op     => 'list',
            active => $self->retrieve_data('active_theme') // '',
            themes => [
                map { +{ id => $_, %{ $themes->{$_} } } }
                sort { lc $themes->{$a}{name} cmp lc $themes->{$b}{name} || $a <=> $b } keys %$themes
            ],
            theme_enabled => $self->settings->{theme_enabled},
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

    my %new;
    for my $s ( grep { !$_->{global} } @SETTINGS ) {
        $new{ $s->{key} } = _clean_setting( $s, scalar $cgi->param( $s->{key} ) );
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

sub _opac_settings {
    my ($self) = @_;
    my $themes = $self->themes;
    return $self->settings( _theme_for_library( $themes, _current_branch() )
            || $themes->{ $self->retrieve_data('active_theme') // '' } );
}

# With Koha's Content-Security-Policy on, inline <style> and <script> need
# the per-request nonce or the browser drops them.
sub _nonce_attr {
    my $nonce = eval {
        require Koha::ContentSecurityPolicy;
        my $csp = Koha::ContentSecurityPolicy->new;
        $csp->is_enabled ? $csp->get_nonce : undef;
    };
    return ( $nonce && $nonce =~ /^[A-Za-z0-9+\/=_-]+$/ ) ? qq{ nonce="$nonce"} : '';
}

sub opac_head {
    my ($self) = @_;
    my $values = $self->_opac_settings;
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

    # The layout settings load last so they win over the layout style.
    my $layout = '';
    Template->new->process( \( eval { $self->mbf_read('css/Settings.css') } // '' ), $values, \$layout );
    $layout = _inline($layout);

    my $attr = _nonce_attr();

    return qq{<style id="celebrian-base"$attr>\n$sheet\n</style>\n}
         . qq{<style id="celebrian-tokens"$attr>\n$css\n</style>\n}
         . ( $theme ? qq{<style id="celebrian-layout-theme"$attr>\n$theme\n</style>\n} : '' )
         . qq{<style id="celebrian-settings"$attr>\n$layout\n</style>\n};
}

sub opac_js {
    my ($self) = @_;
    my $values = $self->_opac_settings;
    return '' unless $values->{theme_enabled};

    # settings that requite celebrian.js get read here
    my %settings = map { $_ => $values->{$_} } qw( search_placeholder library_name library_name_position );
    return '' if $settings{search_placeholder} eq '' && $settings{library_name} eq '';
    my $settings = to_json( \%settings );

    $settings =~ s/</\\u003c/g;    # so a setting can't close the script tag
    my $script = $self->mbf_read('js/celebrian.js');
    my $attr   = _nonce_attr();

    # The braces keep our names out of Koha's own scripts.
    return qq{<script$attr>\n{\nconst celebrian = $settings;\n$script\n}\n</script>\n};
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
        next if $s->{area} && !$values->{"$s->{area}_custom"};    # celebrian.css uses the main colors
        my $v = $values->{ $s->{key} };
        $v = $v eq 'theme' ? "var($s->{font}, var(--cel-stack-system))" : "var(--cel-stack-$v)" if $s->{font};
        $v .= $s->{unit} if $s->{unit};
        push @lines, "$s->{token}: $v;";
    }

    my $derived = _derived_values($values);
    push @lines, "--cel-on-primary: $derived->{on_primary};", "--cel-on-accent: $derived->{on_accent};";

    return ":where(:root) {\n  " . join( "\n  ", @lines ) . "\n}";
}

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

# a subroutine for sanatizing the various inputs
sub _clean_setting {
    my ( $s, $raw ) = @_;
    $raw = '' unless defined $raw;
    $raw =~ s/^\s+|\s+$//g;
    my $t = $s->{type};

    return $raw ? 1 : 0 if $t eq 'boolean';

    if ( $t eq 'color' ) {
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

    # for text: C4::Scrubber's default removes all HTML
    return '' if $raw eq '';
    return substr( C4::Scrubber->new->scrub($raw), 0, 100 );
}

sub _options {
    my ($s) = @_;
    return ref $s->{options} eq 'CODE' ? $s->{options}->() : $s->{options};
}

sub _form_fields {
    my ( $self, $theme ) = @_;
    my $values = $self->settings($theme);

    my %fields;
    for my $s ( grep { !$_->{global} } @SETTINGS ) {
        my %field = ( %$s, value => $values->{ $s->{key} } );
        $field{options} = _options($s) if $s->{options};
        $fields{ $s->{key} } = \%field;
    }
    return \%fields;
}

1;
