package Koha::Plugin::ByWaterSolutions::ByWaterSolutions::Celebrian;

use Modern::Perl;

use base qw(Koha::Plugins::Base);
use JSON;

our $VERSION = "0.0.1";

our $metadata = {
    name             => 'Celebrian',
    author           => 'Lucas Gass',
    description      => 'A new take on Galadriel called Celebrían.',
    date_authored    => '2026-07-13',
    date_updated     => '2026-07-13',
    minimum_version  => '25.1100000',
    maximum_version  => '25.1199000',
    version          => $VERSION,
};

sub new {
    my ( $class, $args ) = @_;

    $args->{'metadata'} = $metadata;
    my $self = $class->SUPER::new($args);

    return $self;
}

sub install {
    my ( $self, $args ) = @_;

    return 1;
}

sub upgrade {
    my ( $self, $args ) = @_;

    return 1;
}

sub uninstall {
    my ( $self, $args ) = @_;

    return 1;
}

sub static_routes {
    my ( $self, $args ) = @_;

    my $spec_str = $self->mbf_read('staticapi.json');
    my $spec     = decode_json($spec_str);

    return $spec;
}

sub api_namespace {
    my ($self) = @_;
    return 'bywatersolutions_celebrian';
}

sub intranet_head {
    my ( $self ) = @_;

    return q|
   <script src="/api/v1/contrib/bywatersolutions_celebrian/static/js/celebrian.js" type="module"></script>
   <link rel="stylesheet" href="/api/v1/contrib/bywatersolutions_celebrian/static/css/celebrian.css">
|;
}
