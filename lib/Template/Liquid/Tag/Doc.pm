package Template::Liquid::Tag::Doc;
our $VERSION = '1.0.23';
use strict;
use warnings;
use base 'Template::Liquid::Tag::Raw';
sub import { Template::Liquid::register_tag('doc') }

# The body is read as text, as raw reads it, and renders nothing.
sub render {''}
1;

=pod

=encoding UTF-8

=head1 NAME

Template::Liquid::Tag::Doc - Documentation inside a template

=head1 Synopsis

    {% doc %}
      Renders a product card.
      @param {object} product
    {% enddoc %}

=head1 Description

The body of C<doc> is never rendered. It is read as text, up to the first
C<{% enddoc %}>, so it may hold Liquid that would not parse, as in Ruby
Liquid.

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
