require ENV['TM_SUPPORT_PATH'] + '/lib/escape'

# Turns the errors of osascript and osacompile into a report with a link to the
# place in the document. Used by the commands Run and Compile.
class AppleScriptError
  # «file»:«start»:«stop»: «kind of error»: «message» («status»)
  RANGE = /\A(.+?):(\d+):(\d+): (.*?): (.*) \((-?\d+)\)$/
  # «file»:«line»: «message» («status»)
  LINE  = /\A(.+?):(\d+): (.*) \((-?\d+)\)$/

  def initialize (path)
    @source = File.read(path, encoding: 'UTF-8').scrub.gsub(/\r\n?/, "\n")
  end

  # The report goes to Executor’s error pipe, which it shows below the output.
  # Returns the HTML to show in the output itself.
  def format (str)
    if report = report_for(str)
      IO.for_fd(ENV['TM_ERROR_FD'].to_i, 'w', autoclose: false).tap { |io| io << report }.flush
      ''
    else
      "<span class=\"err\" style=\"color:red;\">#{htmlize(str)}</span><br/>"
    end
  end

  def report_for (str)
    case str
    when RANGE
      start, kind, message, status = $2.to_i, $4, $5, $6
      before = @source[0...start].to_s
      line   = before.count("\n") + 1
      column = before.length - (before.rindex("\n") || -1)
      report(kind.gsub(/\b\w(?=\w{3,})/) { |m| m.upcase }, message, status, line, column)
    when LINE
      report('Error', $3, $4, $2.to_i)
    end
  end

  private

  def report (kind, message, status, line, column = nil)
    source = @source.lines[line - 1].to_s.chomp
    marker = "\n#{source[0...column - 1].gsub(/[^\t]/, ' ')}↑" if column
    link   = "txmt://open?line=#{line}#{"&amp;column=#{column}" if column}"
    <<~HTML
      <div id="exception_report" class="framed">
      <p id="exception"><strong>#{htmlize(kind)}</strong>: #{htmlize(message)}</p>
      <pre>#{htmlize(source, :no_newline_after_br => true)}#{marker}</pre>
      <blockquote><a href="#{link}">line #{line}#{", column #{column}" if column}</a> in #{htmlize(ENV['TM_DISPLAYNAME'].to_s)}</blockquote>
      <p>Error #{status}.</p>
      </div>
    HTML
  end
end
