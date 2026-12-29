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
    name            => 'Celebrían OPAC theme builder',
    author          => 'ByWater Solutions',
    description     => 'Koha OPAC theme builder',
    date_authored   => '2026-10-03',
    date_updated    => '2026-12-29',
    minimum_version => '26.05',
    maximum_version => undef,
    version         => $VERSION,
};

# defining the directory where themes go
our $THEME_DIR = dirname(__FILE__) . '/Celebrian/themes';

# These are the DEFAULT settings for the config page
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
	options => _theme_options(),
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
        default => '#548300',
        token   => '--cel-primary',
    },
    {
        key     => 'color_accent',
        type    => 'color',
        default => '#0074ad',
        token   => '--cel-accent',
    },
    {
        key     => 'color_text',
        type    => 'color',
        default => '#070707',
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
        default => '#0074ad',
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
        default => '#ffffff',
        token   => '--cel-header-bg',
        area    => 'header',
    },
    {
        key     => 'header_text',
        type    => 'color',
        default => '#0074ad',
        token   => '--cel-header-text',
        area    => 'header',
    },

    # Main search bar
    {
        key     => 'search_bg',
        type    => 'color',
        default => '#f0f3f3',
        token   => '--cel-search-bg',
        area    => 'search',
    },
    {
        key     => 'search_text',
        type    => 'color',
        default => '#070707',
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
        default => '#0074ad',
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
        default => '#070707',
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
        default => '#006394',
        token   => '--cel-breadcrumb-text',
        area    => 'breadcrumb',
    },

    # Footer
    {
        key     => 'footer_bg',
        type    => 'color',
        default => '#f3f3f3',
        token   => '--cel-footer-bg',
        area    => 'footer',
    },
    {
        key     => 'footer_text',
        type    => 'color',
        default => '#0074ad',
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
        map {
            +{
                key     => "result_$_",
                type    => 'select',
                default => 'show',
                options => [ ['show'], ['nolabel'], ['hide'] ],
            }
        } qw( availability online_resources edition type publisher other_title diss_note ratings )
    ),
    {
        key     => 'hide_responsibility',
        type    => 'boolean',
        default => 0,
    },
    # Parts of the detail page: show it, hide its label, or hide it
    (
        map {
            +{
                key     => "detail_$_",
                type    => 'select',
                default => 'show',
                options => [ ['show'], ['nolabel'], ['hide'] ],
            }
        } qw( online_resources edition type publisher other_title diss_note ratings )
    ),
    {
        key     => 'detail_hide_responsibility',
        type    => 'boolean',
        default => 0,
    },
    {
        key     => 'detail_action_buttons',
        type    => 'boolean',
        default => 0,
    },
    {
        key     => 'detail_online_buttons',
        type    => 'boolean',
        default => 0,
    },
    # Search filters to hide
    (
        map {
            +{
                key     => "hide_facet_$_",
                type    => 'boolean',
                default => 0,
            }
        } qw( availability author collection holding itype location series place topic title )
    ),
    # Whether each area follows primary colors (0) or has its own (1)
    # header, search and footer start with their own, to match Koha
    (
        map {
            +{
                key     => "${_}_custom",
                type    => 'boolean',
                default => 1,
            }
        } qw( header search footer )
    ),
    (
        map {
            +{
                key     => "${_}_custom",
                type    => 'boolean',
                default => 0,
            }
        } qw( moresearches login breadcrumb )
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

# get a value for every setting for a theme 
# look at @SETTINGS first 
# THEN look at what is saved in the default theme 
# THEN check what settings are saved in theme 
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

# helper to get the saved settings for the default theme  
# return an empty hash if nothing has been saved to override @SETTINGS
sub _saved_settings {
    my ($self) = @_;
    my $saved = eval { from_json( $self->retrieve_data('settings') // '{}' ) };
    return ref $saved eq 'HASH' ? $saved : {};
}

# helper to get all the saved themes that are NOT the default one 
# returns an empty array if no themes have been added 
sub themes {
    my ($self) = @_;
    my $themes = eval { from_json( $self->retrieve_data('themes') // '{}' ) };
    return ref $themes eq 'HASH' ? $themes : {};
}

# helper to find what theme a given library/branch is using
# returns nothing if the library/branch doesnt use a custom theme 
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
# the config page is both a place to adjust existing themes 
# OR to create new ones 
sub configure {
    my ( $self, $args ) = @_;
    my $cgi = $self->{cgi};
    my $op  = $cgi->param('op') // '';
    my $id  = $cgi->param('theme_id') // '';    # a number, 'default', or '' for a new theme

    my $themes = $self->themes;
    return $self->_back( { message => 'not_found' } )
        if $id ne '' && $id ne 'default' && !$themes->{$id};

    if ( $op eq 'cud-save_settings' ) {
        my $settings = $self->_saved_settings;
        $settings->{ $_->{key} } = _clean_setting( $_, scalar $cgi->param( $_->{key} ) ) for grep { $_->{global} } @SETTINGS;
        my $active = $cgi->param('active_theme') // '';
        $self->store_data( { settings => to_json($settings), active_theme => $themes->{$active} ? $active : '' } );
        return $self->_back( { message => 'settings_saved' } );
    }

    # save the theme 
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
    # delete the theme 
    if ( $op eq 'cud-delete' && $themes->{$id} ) {
        delete $themes->{$id};
        $self->store_data( { themes => to_json($themes) } );
        $self->store_data( { active_theme => '' } ) if $id eq ( $self->retrieve_data('active_theme') // '' );
        return $self->_back( { message => 'theme_deleted' } );
    }

    my $template = $self->get_template( { file => 'configure.tt' } );
    $template->param( message => scalar $cgi->param('message') );
	
    # add a teme 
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

# helper to decide where to go back to after saving or deleting a theme
sub _back {
    my ( $self, $params ) = @_;
    my %query = ( class => ref $self, method => 'configure', %$params );
    my $query = join '&', map { "$_=" . CGI::escape( $query{$_} ) } sort keys %query;
    print $self->{cgi}->redirect("/cgi-bin/koha/plugins/run.pl?$query");
    return;
}

# helper to save a theme from the configure page
# return the theme id, or nothing if the name is blank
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

# helper to list every library, and mark the ones using a given theme
# selected    = this theme already has the library
# other_theme = name of the other theme using it, if there is one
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

# helper to get the settings for the logged in OPAC user, or the unauthticated user getting branch context from Apache
# if there is no theme for the branch try the active one 
# if there is no active them for the branch use the default one  
sub _opac_settings {
    my ($self) = @_;
    my $themes = $self->themes;
    return $self->settings( _theme_for_library( $themes, _current_branch() )
            || $themes->{ $self->retrieve_data('active_theme') // '' } );
}

# deal with nonce and Koha's CSP 
sub _nonce_attr {
    my $nonce = eval {
        require Koha::ContentSecurityPolicy;
        my $csp = Koha::ContentSecurityPolicy->new;
        $csp->is_enabled ? $csp->get_nonce : undef;
    };
    return ( $nonce && $nonce =~ /^[A-Za-z0-9+\/=_-]+$/ ) ? qq{ nonce="$nonce"} : '';
}

# inserting CSS stylesheets where needed 
sub opac_head {
    my ($self) = @_;
    my $values = $self->_opac_settings;
    return '' unless $values->{theme_enabled};

    # the CSS variables
    my $css = _css_tokens($values);

    # css/celebrian.css is the main stylesheet of the plugin, contains baseline CSS  
    my $sheet = eval { $self->mbf_read('css/celebrian.css') } // '';

    # load the stylesheet of the choosen theme from themes/*.css 
    my $theme = $values->{layout_theme} eq 'none' ? ''
        : eval { $self->mbf_read("themes/$values->{layout_theme}.css") } // '';

    # The layout settings load last since they may override other settings from the default or active theme 
    my $layout = '';
    Template->new->process( \( eval { $self->mbf_read('css/Settings.css') } // '' ), $values, \$layout );

    # deal with nonce and CSP 
    my $attr = _nonce_attr();

    #return the needed CSS stylesheets 
    return qq{<style id="celebrian-base"$attr>\n$sheet\n</style>\n}
         . qq{<style id="celebrian-tokens"$attr>\n$css\n</style>\n}
         . ( $theme ? qq{<style id="celebrian-layout-theme"$attr>\n$theme\n</style>\n} : '' )
         . qq{<style id="celebrian-settings"$attr>\n$layout\n</style>\n};
}

# inserting JS where needed 
sub opac_js {
    my ($self) = @_;
    my $values = $self->_opac_settings;
    return '' unless $values->{theme_enabled};

    # settings that requite celebrian.js get read here
    # JS is used to set custom placehold text in OPAC search bar 
    # JS is used to add the library name 
    # JS is used to control the positioning of the library_name 
    my %settings = map { $_ => $values->{$_} } qw( search_placeholder library_name library_name_position );
    return '' if $settings{search_placeholder} eq '' && $settings{library_name} eq '';
    my $settings = to_json( \%settings );

    $settings =~ s/</\\u003c/g;    # so a setting can't close the script tag
    my $script = $self->mbf_read('js/celebrian.js');
    my $attr   = _nonce_attr();

    # The braces keep our names out of Koha's own scripts.
    return qq{<script$attr>\n{\nconst celebrian = $settings;\n$script\n}\n</script>\n};
}

# helper to list the layouts for the config page, one for each file in themes
# the name comes from the "Name:" line at the top of the CSS file
sub _theme_options {
    my @options = ( ['none'] );    # its name is in configure.tt
    opendir my $dh, $THEME_DIR or return \@options;
    # for each CSS file in the themes dir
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

#helper to turn the settings into CSS variables, all Celebrian related CSS variables start with --cel 
sub _css_tokens {
    my ($values) = @_;
    my @lines;

    # only the settings with a token have a CSS variable
    for my $s ( grep { $_->{token} } @SETTINGS ) {

        # skip areas using the main colors, celebrian.css handles those
        next if $s->{area} && !$values->{"$s->{area}_custom"};

        my $v = $values->{ $s->{key} };

        # fonts use a font list from celebrian.css, or the layout's own font
        if ( $s->{font} ) {
            $v = $v eq 'theme' ? "var($s->{font}, var(--cel-stack-system))" : "var(--cel-stack-$v)";
        }

        # px or %
        $v .= $s->{unit} if $s->{unit};

        push @lines, "$s->{token}: $v;";
    }

    # dark or white text, whichever is easier to read on the primary and accent colors
    push @lines, '--cel-on-primary: ' . _readable_on( $values->{color_primary} ) . ';';
    push @lines, '--cel-on-accent: ' . _readable_on( $values->{color_accent} ) . ';';

    return ":where(:root) {\n  " . join( "\n  ", @lines ) . "\n}";
}

# helper to pick dark or white text for a background color
sub _readable_on {
    my ($hex) = @_;
    my @c = map { hex($_) / 255 } ( $hex // '#000000' ) =~ /^#(..)(..)(..)$/;
    return '#ffffff' unless @c == 3;
    my @lin = map { $_ <= 0.04045 ? $_ / 12.92 : ( ( $_ + 0.055 ) / 1.055 )**2.4 } @c;
    my $L = 0.2126 * $lin[0] + 0.7152 * $lin[1] + 0.0722 * $lin[2];
    my $dark = 0.0137; 
    return ( 1.05 / ( $L + 0.05 ) ) >= ( ( $L + 0.05 ) / ( $dark + 0.05 ) ) ? '#ffffff' : '#1f2328';
}

# a subroutine for sanatizing the various inputs
sub _clean_setting {
    my ( $s, $raw ) = @_;
    $raw = '' unless defined $raw;
    $raw =~ s/^\s+|\s+$//g;
    my $t = $s->{type};

    return $raw ? 1 : 0 if $t eq 'boolean';
    # color needs to be a hexcode 
    if ( $t eq 'color' ) {
        return lc $raw if $raw =~ /^#[0-9a-f]{6}$/i;
        return $s->{default};
    }
    #number must be a number
    # if min/max are in the @SETTINGS aplly those 
    if ( $t eq 'number' ) {
        return $s->{default} unless $raw =~ /^\d+(\.\d+)?$/;
        return $s->{min} if defined $s->{min} && $raw < $s->{min};
        return $s->{max} if defined $s->{max} && $raw > $s->{max};
        return $raw + 0;
    }
    # select dropdowns must only use options from given dropdown 
    if ( $t eq 'select' ) {
	my %ok = map { $_->[0] => 1 } @{ $s->{options} };
        return $ok{$raw} ? $raw : $s->{default};
    }
    # no spaces, quotes, brackets or backslashes, since it goes inside url("") in the CSS
    if ( $t eq 'url' ) {
        return $raw if $raw eq '' || $raw =~ m{^(https?://|/)[^\s"'<>()]*$};
        return $s->{default};
    }

    # for text: C4::Scrubber's default removes all HTML, limits to 100 characters 
    return '' if $raw eq '';
    return substr( C4::Scrubber->new->scrub($raw), 0, 100 );
}

# helper to get the fields for the theme form, with their current values
sub _form_fields {
    my ( $self, $theme ) = @_;
    my $values = $self->settings($theme);

    my %fields;
    for my $s ( grep { !$_->{global} } @SETTINGS ) {
        my %field = ( %$s, value => $values->{ $s->{key} } );
        $fields{ $s->{key} } = \%field;
    }
    return \%fields;
}

1;
