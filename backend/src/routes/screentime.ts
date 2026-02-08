import express, { Response, Router } from 'express';
import mongoose from 'mongoose';
import ScreenTimeRecord from '../models/ScreenTimeRecord';
import { authMiddleware, AuthRequest } from '../middleware/auth';

const router: Router = express.Router();

// Helper function to get date string
const getDateString = (date: Date): string => {
  return date.toISOString().split('T')[0];
};

// Helper function to format duration
const formatDuration = (seconds: number): string => {
  const hours = Math.floor(seconds / 3600);
  const minutes = Math.floor((seconds % 3600) / 60);
  const secs = seconds % 60;
  
  if (hours > 0) {
    return `${hours}h ${minutes}m`;
  } else if (minutes > 0) {
    return `${minutes}m ${secs}s`;
  } else {
    return `${secs}s`;
  }
};

// @route   POST /api/screentime/record
// @desc    Create a new screen time record
// @access  Private
router.post('/record', authMiddleware, async (req: AuthRequest, res: Response): Promise<void> => {
  try {
    const { appName, bundleId, category, duration, startTime, endTime } = req.body;
    
    // Validate required fields
    if (!appName || !duration || !startTime || !endTime) {
      res.status(400).json({
        success: false,
        message: 'Please provide appName, duration, startTime, and endTime'
      });
      return;
    }
    
    const record = new ScreenTimeRecord({
      userId: new mongoose.Types.ObjectId(req.userId),
      appName,
      bundleId: bundleId || '',
      category: category || 'Other',
      duration: Math.round(duration),
      startTime: new Date(startTime),
      endTime: new Date(endTime),
      date: getDateString(new Date(startTime))
    });
    
    await record.save();
    
    res.status(201).json({
      success: true,
      message: 'Screen time record created',
      data: {
        record: {
          id: record._id,
          appName: record.appName,
          category: record.category,
          duration: record.duration,
          formattedDuration: formatDuration(record.duration),
          startTime: record.startTime,
          endTime: record.endTime,
          date: record.date
        }
      }
    });
  } catch (error: any) {
    console.error('Create record error:', error);
    
    if (error.name === 'ValidationError') {
      const messages = Object.values(error.errors).map((err: any) => err.message);
      res.status(400).json({
        success: false,
        message: messages.join(', ')
      });
      return;
    }
    
    res.status(500).json({
      success: false,
      message: 'Server error creating record'
    });
  }
});

// @route   GET /api/screentime/today
// @desc    Get today's screen time stats
// @access  Private
router.get('/today', authMiddleware, async (req: AuthRequest, res: Response): Promise<void> => {
  try {
    const today = getDateString(new Date());
    const userId = new mongoose.Types.ObjectId(req.userId);
    
    // Get all records for today
    const records = await ScreenTimeRecord.find({
      userId,
      date: today
    }).sort({ startTime: -1 });
    
    // Calculate totals
    const totalDuration = records.reduce((sum, record) => sum + record.duration, 0);
    
    // Group by app
    const appBreakdown: { [key: string]: { duration: number; category: string } } = {};
    records.forEach(record => {
      if (!appBreakdown[record.appName]) {
        appBreakdown[record.appName] = { duration: 0, category: record.category };
      }
      appBreakdown[record.appName].duration += record.duration;
    });
    
    // Convert to array and sort by duration
    const apps = Object.entries(appBreakdown)
      .map(([appName, data]) => ({
        appName,
        duration: data.duration,
        formattedDuration: formatDuration(data.duration),
        category: data.category,
        percentage: totalDuration > 0 ? Math.round((data.duration / totalDuration) * 100) : 0
      }))
      .sort((a, b) => b.duration - a.duration);
    
    // Group by category
    const categoryBreakdown: { [key: string]: number } = {};
    records.forEach(record => {
      if (!categoryBreakdown[record.category]) {
        categoryBreakdown[record.category] = 0;
      }
      categoryBreakdown[record.category] += record.duration;
    });
    
    const categories = Object.entries(categoryBreakdown)
      .map(([category, duration]) => ({
        category,
        duration,
        formattedDuration: formatDuration(duration),
        percentage: totalDuration > 0 ? Math.round((duration / totalDuration) * 100) : 0
      }))
      .sort((a, b) => b.duration - a.duration);
    
    res.json({
      success: true,
      data: {
        date: today,
        totalDuration,
        formattedTotalDuration: formatDuration(totalDuration),
        recordCount: records.length,
        apps,
        categories
      }
    });
  } catch (error) {
    console.error('Get today stats error:', error);
    res.status(500).json({
      success: false,
      message: 'Server error fetching today stats'
    });
  }
});

// @route   GET /api/screentime/weekly
// @desc    Get weekly screen time stats
// @access  Private
router.get('/weekly', authMiddleware, async (req: AuthRequest, res: Response): Promise<void> => {
  try {
    const userId = new mongoose.Types.ObjectId(req.userId);
    const today = new Date();
    const weekAgo = new Date(today);
    weekAgo.setDate(weekAgo.getDate() - 6); // Include today, so 7 days total
    
    // Get all records for the week
    const records = await ScreenTimeRecord.find({
      userId,
      startTime: { $gte: weekAgo, $lte: today }
    });
    
    // Calculate daily totals
    const dailyTotals: { [key: string]: number } = {};
    
    // Initialize all 7 days with 0
    for (let i = 0; i < 7; i++) {
      const date = new Date(weekAgo);
      date.setDate(date.getDate() + i);
      dailyTotals[getDateString(date)] = 0;
    }
    
    // Sum up durations
    records.forEach(record => {
      if (dailyTotals[record.date] !== undefined) {
        dailyTotals[record.date] += record.duration;
      }
    });
    
    // Convert to array
    const dailyStats = Object.entries(dailyTotals)
      .map(([date, duration]) => ({
        date,
        dayName: new Date(date).toLocaleDateString('en-US', { weekday: 'short' }),
        duration,
        formattedDuration: formatDuration(duration)
      }))
      .sort((a, b) => a.date.localeCompare(b.date));
    
    // Calculate weekly totals
    const totalWeeklyDuration = records.reduce((sum, record) => sum + record.duration, 0);
    const averageDailyDuration = Math.round(totalWeeklyDuration / 7);
    
    // Top apps for the week
    const appTotals: { [key: string]: { duration: number; category: string } } = {};
    records.forEach(record => {
      if (!appTotals[record.appName]) {
        appTotals[record.appName] = { duration: 0, category: record.category };
      }
      appTotals[record.appName].duration += record.duration;
    });
    
    const topApps = Object.entries(appTotals)
      .map(([appName, data]) => ({
        appName,
        duration: data.duration,
        formattedDuration: formatDuration(data.duration),
        category: data.category
      }))
      .sort((a, b) => b.duration - a.duration)
      .slice(0, 5);
    
    res.json({
      success: true,
      data: {
        startDate: getDateString(weekAgo),
        endDate: getDateString(today),
        totalDuration: totalWeeklyDuration,
        formattedTotalDuration: formatDuration(totalWeeklyDuration),
        averageDailyDuration,
        formattedAverageDuration: formatDuration(averageDailyDuration),
        dailyStats,
        topApps
      }
    });
  } catch (error) {
    console.error('Get weekly stats error:', error);
    res.status(500).json({
      success: false,
      message: 'Server error fetching weekly stats'
    });
  }
});

// @route   GET /api/screentime/stats
// @desc    Get overall screen time statistics
// @access  Private
router.get('/stats', authMiddleware, async (req: AuthRequest, res: Response): Promise<void> => {
  try {
    const userId = new mongoose.Types.ObjectId(req.userId);
    const { startDate, endDate } = req.query;
    
    // Build date filter
    const dateFilter: any = { userId };
    
    if (startDate) {
      dateFilter.startTime = { $gte: new Date(startDate as string) };
    }
    
    if (endDate) {
      if (dateFilter.startTime) {
        dateFilter.startTime.$lte = new Date(endDate as string);
      } else {
        dateFilter.startTime = { $lte: new Date(endDate as string) };
      }
    }
    
    // Get aggregated stats
    const stats = await ScreenTimeRecord.aggregate([
      { $match: dateFilter },
      {
        $group: {
          _id: null,
          totalDuration: { $sum: '$duration' },
          recordCount: { $sum: 1 },
          uniqueDays: { $addToSet: '$date' },
          uniqueApps: { $addToSet: '$appName' }
        }
      }
    ]);
    
    if (stats.length === 0) {
      res.json({
        success: true,
        data: {
          totalDuration: 0,
          formattedTotalDuration: '0s',
          recordCount: 0,
          uniqueDays: 0,
          uniqueApps: 0,
          averageDailyDuration: 0,
          formattedAverageDuration: '0s'
        }
      });
      return;
    }
    
    const result = stats[0];
    const uniqueDaysCount = result.uniqueDays.length;
    const averageDailyDuration = uniqueDaysCount > 0 
      ? Math.round(result.totalDuration / uniqueDaysCount) 
      : 0;
    
    res.json({
      success: true,
      data: {
        totalDuration: result.totalDuration,
        formattedTotalDuration: formatDuration(result.totalDuration),
        recordCount: result.recordCount,
        uniqueDays: uniqueDaysCount,
        uniqueApps: result.uniqueApps.length,
        averageDailyDuration,
        formattedAverageDuration: formatDuration(averageDailyDuration)
      }
    });
  } catch (error) {
    console.error('Get stats error:', error);
    res.status(500).json({
      success: false,
      message: 'Server error fetching stats'
    });
  }
});

// @route   GET /api/screentime/records
// @desc    Get screen time records with pagination
// @access  Private
router.get('/records', authMiddleware, async (req: AuthRequest, res: Response): Promise<void> => {
  try {
    const userId = new mongoose.Types.ObjectId(req.userId);
    const { date, page = '1', limit = '20' } = req.query;
    
    const pageNum = parseInt(page as string, 10);
    const limitNum = parseInt(limit as string, 10);
    const skip = (pageNum - 1) * limitNum;
    
    const filter: any = { userId };
    
    if (date) {
      filter.date = date;
    }
    
    const [records, total] = await Promise.all([
      ScreenTimeRecord.find(filter)
        .sort({ startTime: -1 })
        .skip(skip)
        .limit(limitNum),
      ScreenTimeRecord.countDocuments(filter)
    ]);
    
    const formattedRecords = records.map(record => ({
      id: record._id,
      appName: record.appName,
      bundleId: record.bundleId,
      category: record.category,
      duration: record.duration,
      formattedDuration: formatDuration(record.duration),
      startTime: record.startTime,
      endTime: record.endTime,
      date: record.date
    }));
    
    res.json({
      success: true,
      data: {
        records: formattedRecords,
        pagination: {
          page: pageNum,
          limit: limitNum,
          total,
          totalPages: Math.ceil(total / limitNum)
        }
      }
    });
  } catch (error) {
    console.error('Get records error:', error);
    res.status(500).json({
      success: false,
      message: 'Server error fetching records'
    });
  }
});

// @route   DELETE /api/screentime/record/:id
// @desc    Delete a screen time record
// @access  Private
router.delete('/record/:id', authMiddleware, async (req: AuthRequest, res: Response): Promise<void> => {
  try {
    const userId = new mongoose.Types.ObjectId(req.userId);
    const recordId = req.params.id;
    
    const record = await ScreenTimeRecord.findOneAndDelete({
      _id: recordId,
      userId
    });
    
    if (!record) {
      res.status(404).json({
        success: false,
        message: 'Record not found'
      });
      return;
    }
    
    res.json({
      success: true,
      message: 'Record deleted successfully'
    });
  } catch (error) {
    console.error('Delete record error:', error);
    res.status(500).json({
      success: false,
      message: 'Server error deleting record'
    });
  }
});

// @route   POST /api/screentime/sync
// @desc    Bulk sync screen time records from device
// @access  Private
router.post('/sync', authMiddleware, async (req: AuthRequest, res: Response): Promise<void> => {
  try {
    const { records, dailySummaries } = req.body;
    const userId = new mongoose.Types.ObjectId(req.userId);
    
    let createdCount = 0;
    let updatedCount = 0;
    let errors: string[] = [];
    
    // Process individual records if provided
    if (records && Array.isArray(records)) {
      for (const record of records) {
        try {
          const { appName, bundleId, category, duration, startTime, endTime, date } = record;
          
          // Check if record already exists (same user, app, and time range)
          const existingRecord = await ScreenTimeRecord.findOne({
            userId,
            appName,
            startTime: new Date(startTime),
            endTime: new Date(endTime)
          });
          
          if (existingRecord) {
            // Update existing record
            existingRecord.duration = duration;
            existingRecord.category = category || existingRecord.category;
            await existingRecord.save();
            updatedCount++;
          } else {
            // Create new record
            const newRecord = new ScreenTimeRecord({
              userId,
              appName,
              bundleId: bundleId || '',
              category: category || 'Other',
              duration: Math.round(duration),
              startTime: new Date(startTime),
              endTime: new Date(endTime),
              date: date || getDateString(new Date(startTime))
            });
            await newRecord.save();
            createdCount++;
          }
        } catch (err: any) {
          errors.push(`Failed to sync record: ${err.message}`);
        }
      }
    }
    
    // Process daily summaries if provided
    if (dailySummaries && Array.isArray(dailySummaries)) {
      for (const summary of dailySummaries) {
        try {
          const { date, appRecords } = summary;
          
          if (appRecords && Array.isArray(appRecords)) {
            for (const appRecord of appRecords) {
              const { bundleId, appName, category, totalSeconds, sessions } = appRecord;
              
              // Process each session
              if (sessions && Array.isArray(sessions)) {
                for (const session of sessions) {
                  const { startTime, endTime, durationSeconds } = session;
                  
                  const existingRecord = await ScreenTimeRecord.findOne({
                    userId,
                    appName,
                    startTime: new Date(startTime),
                    endTime: new Date(endTime)
                  });
                  
                  if (!existingRecord) {
                    const newRecord = new ScreenTimeRecord({
                      userId,
                      appName,
                      bundleId: bundleId || '',
                      category: category || 'Other',
                      duration: durationSeconds,
                      startTime: new Date(startTime),
                      endTime: new Date(endTime),
                      date
                    });
                    await newRecord.save();
                    createdCount++;
                  }
                }
              } else {
                // No sessions, create aggregate record
                const endTime = new Date();
                const startTime = new Date(endTime.getTime() - totalSeconds * 1000);
                
                const existingAggregate = await ScreenTimeRecord.findOne({
                  userId,
                  appName,
                  date
                });
                
                if (existingAggregate) {
                  existingAggregate.duration = totalSeconds;
                  await existingAggregate.save();
                  updatedCount++;
                } else {
                  const newRecord = new ScreenTimeRecord({
                    userId,
                    appName,
                    bundleId: bundleId || '',
                    category: category || 'Other',
                    duration: totalSeconds,
                    startTime,
                    endTime,
                    date
                  });
                  await newRecord.save();
                  createdCount++;
                }
              }
            }
          }
        } catch (err: any) {
          errors.push(`Failed to sync summary: ${err.message}`);
        }
      }
    }
    
    res.json({
      success: true,
      message: `Sync completed: ${createdCount} created, ${updatedCount} updated`,
      data: {
        createdCount,
        updatedCount,
        errors: errors.length > 0 ? errors : undefined
      }
    });
  } catch (error: any) {
    console.error('Sync error:', error);
    res.status(500).json({
      success: false,
      message: 'Server error during sync'
    });
  }
});

// @route   GET /api/screentime/export
// @desc    Export all screen time data for backup
// @access  Private
router.get('/export', authMiddleware, async (req: AuthRequest, res: Response): Promise<void> => {
  try {
    const userId = new mongoose.Types.ObjectId(req.userId);
    
    const records = await ScreenTimeRecord.find({ userId })
      .sort({ date: -1, startTime: -1 });
    
    // Group by date
    const dailySummaries: { [key: string]: any } = {};
    
    records.forEach(record => {
      if (!dailySummaries[record.date]) {
        dailySummaries[record.date] = {
          date: record.date,
          totalSeconds: 0,
          appRecords: {}
        };
      }
      
      dailySummaries[record.date].totalSeconds += record.duration;
      
      if (!dailySummaries[record.date].appRecords[record.appName]) {
        dailySummaries[record.date].appRecords[record.appName] = {
          appName: record.appName,
          bundleId: record.bundleId,
          category: record.category,
          totalSeconds: 0,
          sessions: []
        };
      }
      
      dailySummaries[record.date].appRecords[record.appName].totalSeconds += record.duration;
      dailySummaries[record.date].appRecords[record.appName].sessions.push({
        startTime: record.startTime,
        endTime: record.endTime,
        durationSeconds: record.duration
      });
    });
    
    // Convert to array format
    const exportData = Object.values(dailySummaries).map((summary: any) => ({
      ...summary,
      appRecords: Object.values(summary.appRecords)
    }));
    
    res.json({
      success: true,
      data: {
        exportedAt: new Date().toISOString(),
        recordCount: records.length,
        dayCount: Object.keys(dailySummaries).length,
        dailySummaries: exportData
      }
    });
  } catch (error) {
    console.error('Export error:', error);
    res.status(500).json({
      success: false,
      message: 'Server error exporting data'
    });
  }
});

export default router;
