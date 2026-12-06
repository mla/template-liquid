package Template::Liquid::Tag::Liquid;
our $VERSION = '1.0.23';
use strict;
use warnings;
require Template::Liquid::Error;
require Template::Liquid::Document;
use base 'Template::Liquid::Tag';
sub import { Template::Liquid::register_tag('liquid') }

# Each line is a tag without its delimiters, parsed as if it were {% line %};
# a line starting with # is a comment.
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
    my $s = bless {name     => 'liquid',
                   tag_name => $args->{'tag_name'},
                   template => $args->{'template'},
                   markup   => $args->{'markup'}
    }, $class;
    my @tokens = map {"{% $_ %}"}
        grep { length && !m[^#] }
        map  {s[^\s+|\s+$][]gr}
        split m[\n], defined $args->{'attrs'} ? $args->{'attrs'} : '';

    # The lines are already counted in the tag's own token.
    my %cursor = map { $_ => $args->{'template'}{$_} } qw[line column];
    $s->{document}
        = Template::Liquid::Document->new({template => $args->{'template'}});
    $s->{document}->parse(\@tokens);
    @{$args->{'template'}}{keys %cursor} = values %cursor;
    return $s;
}
sub render { $_[0]{document}->render }
1;

=pod

=encoding UTF-8

=head1 NAME

Template::Liquid::Tag::Liquid - Several tags in one, one per line

=head1 Synopsis

    {% liquid
      assign total = 0
      for item in cart
        assign total = total | plus: item.price
      endfor
      # a comment
      echo total
    %}

=head1 Description

Each line of a C<liquid> tag is a tag without its C<{%> and C<%}>; output is
written with L<echo|Template::Liquid::Tag::Echo>. A line starting with C<#> is
a comment. As in Ruby Liquid.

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
