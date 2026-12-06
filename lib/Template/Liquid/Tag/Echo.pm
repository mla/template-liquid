package Template::Liquid::Tag::Echo;
our $VERSION = '1.0.23';
use strict;
use warnings;
require Template::Liquid::Error;
use base 'Template::Liquid::Tag';
sub import { Template::Liquid::register_tag('echo') }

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
    my $markup = defined $args->{'attrs'} ? $args->{'attrs'} : '';
    $markup =~ s[^\s+|\s+$][]g;
    my $s = bless {name     => 'echo',
                   tag_name => $args->{'tag_name'},
                   template => $args->{'template'},
                   markup   => $args->{'markup'}
    }, $class;
    $s->{output} = $s->_variable($markup, $args->{'markup'});
    return $s;
}
sub render { $_[0]{output}->render }
1;

=pod

=encoding UTF-8

=head1 NAME

Template::Liquid::Tag::Echo - Output from inside a tag

=head1 Synopsis

    {% echo product.title | upcase %}

=head1 Description

C<{% echo name | filter %}> renders exactly as C<{{ name | filter }}> does.
It exists for the L<liquid|Template::Liquid::Tag::Liquid> tag, whose lines
are tags, as in Ruby Liquid.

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
