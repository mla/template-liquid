package Template::Liquid::Tag::Ifchanged;
our $VERSION = '1.0.23';
use strict;
use warnings;
require Template::Liquid::Error;
use base 'Template::Liquid::Tag';
sub import { Template::Liquid::register_tag('ifchanged') }

sub new {
    my ($class, $args) = @_;
    raise Template::Liquid::Error {type     => 'Context',
                                   template => $args->{template},
                                   message  => 'Missing template argument',
                                   fatal    => 1
        }
        if !defined $args->{'template'};
    raise Template::Liquid::Error {type     => 'Context',
                                   template => $args->{template},
                                   message  => 'Missing parent argument',
                                   fatal    => 1
        }
        if !defined $args->{'parent'};
    return
        bless {name     => 'ifchanged',
               nodelist => [],
               tag_name => $args->{'tag_name'},
               end_tag  => 'end' . $args->{'tag_name'},
               template => $args->{'template'},
               parent   => $args->{'parent'},
               markup   => $args->{'markup'}
        }, $class;
}

# The body, unless it is what the last ifchanged rendered: one register for
# every ifchanged in the render, as in Ruby Liquid.
sub render {
    my ($s)  = @_;
    my $out  = $s->SUPER::render();
    my $last = \$s->{template}{ifchanged};
    return '' if defined $$last && $$last eq $out;
    return $$last = $out;
}
1;

=pod

=encoding UTF-8

=head1 NAME

Template::Liquid::Tag::Ifchanged - Output only what changed

=head1 Synopsis

    {% for product in products %}
      {% ifchanged %}<h2>{{ product.vendor }}</h2>{% endifchanged %}
      {{ product.title }}
    {% endfor %}

=head1 Description

C<ifchanged> renders its body only when it differs from what the last
C<ifchanged> rendered, so a heading is printed once for each run of the same
value. As in Ruby Liquid.

=head1 Author

Sanko Robinson <sanko@cpan.org> - http://sankorobinson.com/

The original Liquid template system was developed by jadedPixel
(http://jadedpixel.com/) and Tobias Lütke (http://blog.leetsoft.com/).

=head1 License and Legal

Copyright (C) 2012-2022 by Sanko Robinson E<lt>sanko@cpan.orgE<gt>

This program is free software; you can redistribute it and/or modify it under
the terms of The Artistic License 2.0.  See the F<LICENSE> file included with
this distribution or http://www.perlfoundation.org/artistic_license_2_0.  For
clarification, see http://www.perlfoundation.org/artistic_2_0_notes.

When separated from the distribution, all original POD documentation is covered
by the Creative Commons Attribution-Share Alike 3.0 License.  See
http://creativecommons.org/licenses/by-sa/3.0/us/legalcode.  For clarification,
see http://creativecommons.org/licenses/by-sa/3.0/us/.

=cut
